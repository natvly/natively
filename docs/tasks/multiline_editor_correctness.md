# Multiline editor correctness investigation

Status: fixes accepted by the user after manual testing; automated suites passed.

## Final acceptance and report — September 25

User reported: “I did the manual test and everything has been fix.” This is
user-reported acceptance of the handed-off manual checks, not an additional
agent-performed test. Historical pending/failure entries below document the
investigation sequence and are superseded by the subsequent fixes/results.

1. **Root causes:** fixed multiline edits invalidated intrinsic layout using
   live text; incompatible editor types retained native identity; replacement
   focus was requested before Android attachment; multiline hint admission was
   missing; Android vertical gravity could be lost during alignment updates;
   scroll-layer decoration coordinates/implicit animations needed correction;
   minimum-height surplus remained below top-aligned text; growing focused
   editors did not request visibility when their actual height increased.
2. **Files changed for this slice:** widget `text_field.dart`,
   `text_form_field.dart`, intrinsic measurement and FFI measurement service;
   iOS/Android host and measurement implementations; their Dart/Swift/Kotlin
   tests; example acceptance surfaces; Flutter text-field oracle and fixtures;
   text-input/API/supported-surface documentation. The worktree also contains
   earlier Phase 13 and user changes; its complete diff is not attributable
   solely to this multiline fix.
3. **Architecture:** retained genuine UITextField/UITextView/EditText and native
   editing ownership. Replacement is above NativeDiffer; its identity invariant
   remains intact. Existing intrinsic/native measurement, event transport,
   focus and deferred visibility paths were extended. No new rendering path,
   selection implementation, layout engine, or third-party dependency.
4. **Regression coverage:** default single-line; fixed five-line native control;
   minLines 1/3/5 and unlimited maximum; illegal combinations; native hint;
   Android TOP plus horizontal alignment; replacement identity/controller/
   focus; native selection/composing non-replay; fixed 10/10,000-character edits
   without outer relayout; nonzero-offset UIKit decoration; padding and growth
   reveal. Tests are in the existing widget/layout and native host suites.
5. **Automated commands/results:** exact commands appear in the verification
   handoff below. Fresh results: 357 Dart, 66 macOS host, 104 Android JVM, and
   26 real UIKit tests passed, with zero failures. UIKit session 37312 completed
   exit 0; `/tmp/natively-final-uikit.log` ends `TEST SUCCEEDED`. Its clipboard
   permission wait was resolved; no test was skipped to bypass it.
6. **iOS runtime:** agent launched/interacted with the example; observed native
   input, hints and undo/redo, growth through seven lines, fixed large-text
   overflow, range edits, keyboard actions and focused editor replacement.
   Specific evidence and bounded observations are recorded chronologically.
7. **Android runtime:** agent launched/interacted using adb and onscreen keys;
   observed top-aligned editing, hint clear/return, large native paste, internal
   scrolling, handle range replacement, seven-line growth/cap and corrected
   focus across replacement. User subsequently accepted the manual checklist.
8. **iOS large paste/handles:** manually verified by the agent with 140
   paragraphs and both selection handles, followed by replacement, another
   paste and deletion. Recorded overflow motion kept the border stationary in
   inspected frames. User reports the manual checks are now fixed.
9. **5→1→5:** manually exercised on both platforms; final rebuilt-app checks
   retained focus and accepted subsequent typing without refocusing. Native
   single-line normalization follows the platform rather than Dart emulation.
10. **Limitations:** native single-/multiline baseline differences are expressly
    accepted by the user; pixel identity with Flutter is not promised. The
    current example's two-line label still accompanies minLines: 1; do not
    represent that particular surface as an exact minLines: 2 runtime check.
    The user supplied final manual acceptance; no detailed per-step results
    beyond that statement were supplied. Full Phase 13 completion is not claimed.

Existing abstractions inspected:
- TextField/TextFormField state and private native editor element; NativeDiffer.
- IntrinsicLeafLayoutNode and native measurement hosts.
- FocusNode/FocusClient, native host editing callbacks and property projection.
- Native decoration hosting and ScrollVisibilityHost.

Reason a new abstraction is necessary:
- No new architectural abstraction was necessary; existing owners were extended.

Flutter API verified: TextField/TextFormField line limits and hint API, with the
complete constructor classifications maintained in docs/API_FIDELITY.md.
Flutter baseline: 3.47.2 / Dart 3.13.2; recorded oracle geometry fixtures.
Intentional deviations: accepted native text metrics/alignment and native
single-line normalization; native controls retain editing/IME ownership.
Deferred/not-admitted public surface remains separately classified in the API
audit; this acceptance does not promote those parameters to supported.

## Verification handoff — September 25, 21:15

User requested to take over manual testing after repeated verification. Do not
interact with, reload, restart, or close either device while that testing is in
progress. No implementation changes were made during this handoff.

Fresh automated results (not cached):

- Repository root: `dart test packages/natively_layout/test packages/natively_widgets/test/text_field_test.dart packages/natively_widgets/test/form_autofill_test.dart --reporter expanded` — 357 passed; `/tmp/natively-final-dart.log`.
- `native/ios`: `swift test` — 66 passed; `/tmp/natively-final-swift.log`. These are macOS host tests, not UIKit runtime tests.
- `example/counter/android`: `./gradlew testDebugUnitTest --rerun-tasks` — exit 0, 104 tests, zero failures/errors/skips across six XML suites under `example/counter/build/app/test-results/testDebugUnitTest/`; `/tmp/natively-final-android.log`.
- Full UIKit rerun remains live in session 37312, not passed or failed. Command from `example/counter/ios`: `xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests test CODE_SIGNING_ALLOWED=NO 'FLUTTER_TARGET=/Users/binemmanuel/Projects/natively (antigravity)/example/counter/lib/counter_acceptance_main.dart'`. Log: `/tmp/natively-final-uikit.log`.

The UIKit pause is positively identified: process sample
`/tmp/natively-uikit-stall.sample` shows RunnerTests.swift:1105 waiting in
`UIPasteboard.general.items`; `/tmp/natively-stalled-test.png` shows the system
Allow Paste alert. Coordinate attempts did not dismiss it. The user was told
they may tap Allow Paste. Do not restart the run because of elapsed time.

Manual handoff covers large paste/internal scrolling/both handles/range edits,
one-to-seven-line growth and caret visibility, focused 5→1→5 replacement, and
padding/hint behavior on both platforms. Current FormScreen's field labeled
two-line minimum actually has minLines: 1; its label is not evidence of the
objective's exact minLines: 2 case. Earlier chronological entries describing
that label alone cannot establish its configuration at the time. Keep exact
two-line runtime acceptance unproven until verified.

Goal remains active. A user confirmation will be recorded as user-reported
evidence, not misrepresented as an agent-performed interaction.

## iOS post-reload runtime checks — September 25, 21:04–21:07

Completed the remaining edit steps on the 140-paragraph fixed field after the
earlier two-handle expansion: native `t` replaced the selected text, native
Command-V inserted `Accessibility` at that caret, and Backspace removed its
final character. AX confirmed the resulting `t Accessibilit and scrolling under
platform control.` line. The fixed border stayed in place during these edits.

Recorded a real CoreGraphics drag inside this overflowing UITextView in
`/tmp/ios-overflow-2104.mov`. Inspected the motion interval at 12 frames/second
using `/tmp/ios-overflow-motion.png`: text moved from paragraph 138 toward 137
while the border remained stationary, with no visible oscillation in these
sampled frames. This is evidence for this recorded gesture, not a claim that
every possible selection/scroll gesture is jitter-free.

For growth, preserved the user's existing text in the first growing field and
used the initially empty TextFormField below it. Source confirms that despite
its two-line label it currently has minLines: 1/maxLines: 5. Actual onscreen
keys entered seven distinct lines: `s`, `t`, `y`, `u`, `I`, `o`, `p` (the native
keyboard capitalized `i`). The field grew through five lines, capped its
height, and internally revealed the last lines. Its settled bottom border and
caret remained above the keyboard. Evidence: `/tmp/ios-growth-4.png` through
`/tmp/ios-growth-7.png` plus the settled Simulator observation showing y–p.
Immediate screenshots include native reveal-animation intermediates; the
settled state was separately inspected. A subsequent downward drag revealed
the beginning and also moved the parent form; it is not evidence of isolated
internal scrolling with a stationary parent. Neither device was restarted or
closed. No production code changed during these runtime checks.

## Android growth-reveal runtime check — September 25, 21:02

With the growth correction loaded in the running example on emulator-5554,
used actual onscreen Return and `t` keys to grow the field from one to seven
lines, capturing each step. The caret and bottom border remained above the
keyboard. The viewport grew through five lines and retained its five-line
height at six/seven lines. UIAutomator confirmed seven newline-separated `t`
values in the focused native EditText; its settled bounds were
`[60,1431][1220,1788]`, above the keyboard beginning at approximately y=1848.
Screenshots: `/tmp/growth-two.png`, `/tmp/growth-3.png` through
`/tmp/growth-7.png`, and `/tmp/growth-seven-settled.png`.

A downward gesture inside the editor moved the caret in the captured result;
with identical line contents this does not independently prove touch scrolling.
Six onscreen Backspace taps then reduced the visible field to four lines while
keeping it above the keyboard (`/tmp/growth-delete.png`). The five-line cap and
growth visibility are verified for this Android sequence, but distinct-line
touch scrolling and the corresponding updated iOS growth sequence remain to be
checked. No production code or device lifecycle changed during this check.

## iOS input access restored and both handles dragged — September 25, 20:58

After the user enabled Accessibility, AXIsProcessTrusted returned true. Authorized
CoreGraphics mouse events now reach the Pro Max simulator at its actual negative
desktop coordinates. A native paste shortcut inserted 140 paragraphs into the
fixed multiline field. The previous device clipboard value (`Accessibility`)
was restored afterward. Double-click selected `Native` in paragraph 139; dragged
the leading selection handle left to the paragraph start, then dragged the
trailing handle right through `selection`. Screenshots after each gesture showed
the selection expanding and both handles attached to its endpoints, with the
same outer field border. Final device capture:
`/tmp/natively-ios-both-handles-expanded.png`.

This clears the input-access blocker and verifies both handle drags in this
large-paste state. It does not yet prove continuous jitter-free scrolling or
runtime acceptance of the newly added growth-reveal fix. The app has not been
reloaded with that Dart fix during this check. User-entered growing-field text
was left untouched; no simulator or emulator was restarted or closed.

## Authorized growing-field reveal correction

After explicit permission to address the growth case, added a regression that
focuses a minLines: 1/maxLines: 5 editor under keyboard insets, then grows it
through 2, 5, 6 and 7 lines. It failed before implementation because no new
EnsureVisibleMutation was produced at two lines. The editor now remembers its
last laid-out height and uses its existing deferred visibility request only on
actual growth with bottom keyboard occlusion. The existing focus guard remains
authoritative. Capped edits at six/seven lines produce no additional reveal.
No ListView padding, native scrolling policy, ABI, or editing-state projection
was changed. Existing abstractions inspected: IntrinsicLeafLayoutNode.onLayout,
_NativeTextEditorElement._scheduleEnsureVisible, ScrollVisibilityHost. No new
abstraction was necessary; the widget element owns joining growth and visibility.

`dart test packages/natively_layout/test packages/natively_widgets/test/text_field_test.dart packages/natively_widgets/test/form_autofill_test.dart --reporter expanded`
passed 357 tests (log `/tmp/natively-growth-reveal-tests.log`).
`dart analyze packages/natively_widgets/lib/src/text_field.dart packages/natively_widgets/test/text_field_test.dart`
reported no issues. Runtime verification of this correction is pending on both
platforms; these test results do not establish runtime acceptance.

## Current-state regression recheck — September 25, 20:47

- `dart test packages/natively_layout/test packages/natively_widgets/test/text_field_test.dart packages/natively_widgets/test/form_autofill_test.dart --reporter compact` from the repository root: 356 passed, exit 0.
- `swift test` from `native/ios`: 66 passed, exit 0. These are macOS host tests, not real UIKit gesture acceptance.
- `./gradlew testDebugUnitTest` from `example/counter/android`: build successful, exit 0; test task UP-TO-DATE, so this invocation reused the existing passing test results rather than executing the tests again.
- Rechecked the authorized alternative macOS input path with `AXIsProcessTrusted()`: still false. Authorization in the conversation does not grant OS Accessibility access. iOS selection-handle drags remain unverified.

Completion is still not proven: continuous overflow gesture stability, the iOS
large-paste handle sequence, and exact growing-field runtime coverage remain
outstanding. The previously observed caret occlusion during growth must not be
reported as a pass. User ListView padding and native hint alignment are unchanged.

## Native alignment decision and Android handle check — September 25, 20:46

User explicitly accepted preserving native text alignment when switching between
single-line and multiline controls. The observed small hint displacement is
therefore accepted; no custom hint/text positioning correction is required.

On emulator-5554, the current fixed five-line editor still contained the large
paste, internally scrolled near paragraphs 137–138. Long-pressed `editing`,
dragged its left native handle to include `Native`, then dragged its right
handle to include `keeps`. Both endpoints remained visually attached to the
selected range in the captured states. Tapped the actual onscreen `t` key:
paragraph 137 became `Paragraph 137: t selection and scrolling under platform
control.` The border stayed at the same position and size in these screenshots.
Evidence: `/tmp/natively-android-handles.png`,
`/tmp/natively-android-left-handle.png`,
`/tmp/natively-android-right-handle.png`, and
`/tmp/natively-android-range-replaced.png`.
These observations verify both handle drags and selected-range replacement on
Android, not continuous-frame absence of jitter or the outstanding iOS handle
test. No production code changed in this check.

## Current-build empty hint transition — September 25, 20:41

Cleared the fixed field's 140-paragraph text using native Command-A/Backspace;
the multiline hint returned without resizing its fixed border. Captured
`/tmp/natively-hint-current-five.png`, then pressed Switch editor 5 → 1 and
captured `/tmp/natively-hint-current-one.png`. The field top stayed fixed but
the single-line hint was visibly lower. This reproduces the user's recorded
issue on the current rebuilt app, independently of keyboard opening/scrolling.
The native caret appeared in the new single-line control and no error UI
appeared. Exact pixel displacement was not measured. The earlier code finding
(single-line inset rectangle with UIKit vertical placement versus multiline
UILabel at textContainerInset.top) remains the relevant positioning difference.

## iOS native delete/undo/redo and hint — September 25, 20:40

With growing editor focused and containing `tt\nt\nt\nt\nt\nt`, sent native
Command-A through Simulator. Screenshot showed the selected multiline range
and native selection handles; the simulator hid the software keyboard during
the shortcut. Sent Backspace: AX became empty, the field shrank, and `Enter
seven lines` reappeared. Command-Z restored the exact six-line text and hid the
hint; Command-Shift-Z emptied the field and restored the hint again. Each step
was checked using AX and a screenshot. These are native keyboard-shortcut
checks, not onscreen keyboard input or selection-handle dragging. No production
code changed; the independent empty 5↔1 hint-position issue remains unresolved.

## iOS growth follow-up — September 25, 20:38–20:39

Tapped Password then its actual onscreen Done button: keyboard dismissed.
Captured `/tmp/natively-ios-growing-seven-done.png`; seven-line AX value remained,
while the growing field displayed five lines in a roughly 118-screen-pixel
border (CUA window screenshot). This is a settled overflow observation, not a
comparison of measured heights at exactly five, six, and seven lines.
Retapping the growing editor moved the caret within the text. One onscreen
Backspace joined the first two lines: AX became `tt\nt\nt\nt\nt\nt`.
The screenshot showed the caret between the joined characters; this verifies
a native middle-of-text newline deletion, not an end-of-text deletion. The
field was revealed on refocus, unlike its earlier growth while already focused.
All devices remain running; no production code changed during this check.

## iOS growing-field keyboard check — September 25, 20:36

Clicked the growing field through accessibility and entered seven `t` lines
using actual onscreen `t` and Return buttons. AX confirmed native text updates.
The empty hint disappeared; the border visibly grew between one and two lines.
At later lines the lower field and caret were obscured by the keyboard, so these
screenshots do **not** verify the five-line cap or overflow caret visibility.
No broad keyboard/outer-scroll correction was made. Handle dragging remains
unverified: the user authorized alternative input, but `AXIsProcessTrusted()`
returned false and AppleScript returned assistive-access error -1728.

Code follow-up: `_TextFieldElement.performRebuild` schedules reveal when view
insets change, and `_handleFocusNodeChange` schedules it on focus gain. Its
`_syncLayoutGeometry` onLayout callback marks native geometry and minimum-height
surplus properties only; it does not schedule reveal when a focused growing
field increases height. This is consistent with the observed later lines
extending behind an already-open keyboard, but is not evidence that ListView
padding is wrong. A correction must not reintroduce per-edit reveal/scroll
interference for fixed-height overflowing editors. No scrolling patch was made.


## iOS Pro Max accessibility runtime verification — September 25, 20:31

Rebuilt and launched current acceptance entrypoint on the user-permitted Pro Max
BE4D4887-638A-4E77-953C-390C16B6131A without restarting either simulator.
Run session 18501, VM service `http://127.0.0.1:65251/51npu4dqXwE=/`.
Accessibility-target clicks work here; coordinate clicks still fail with
`windowNotFoundAtPosition`. Used actual onscreen keyboard buttons to type `t`,
switched 5 → 1, typed `y` without retapping, switched 1 → 5, typed `u` without
retapping. Result `tyu`, keyboard retained, Done/Return changed appropriately.
Double-clicking the editor accessibility target selected the word natively.

CUA paste then inserted the device's existing 140-paragraph acceptance clipboard
(not the different text supplied to CUA paste). Verified actual AX value and
screenshot: paragraphs 138–140 visible in the fixed viewport. Keyboard became
hidden during Simulator paste. Invoked the editor's exposed native Scroll Up
accessibility action; paragraphs 135–137 became visible, with the same field
border and adjacent label/button positions in settled screenshots.
This establishes native paste and internal scroll, not gesture-level jitter
absence or selection-handle dragging. Coordinate drag testing remains unavailable.
No iOS production code changed in this step.

## Hint transition oracle — September 25, follow-up

Checked current code: `NativelyTextField.placeholderRect` supplies the entire
inset rectangle to UIKit, while `NativelyTextView.refreshPlaceholder` sizes a
UILabel and places its frame at `textContainerInset.top`. The minimum-height
surplus adjustment applies to growing multiline minimums; fixed five-line
viewports have no such surplus. These are distinct placement paths, not a
scrolling defect. This inspection does not establish a safe baseline correction.

Added independently keyed empty outlined/filled maxLines 1 and 5 cases to the
Flutter oracle, recording the actual hint rectangle as well as the editable
rectangle. Flutter 3.47.2 gives hint top 16 and height 24 for both; field heights
are 56 and 152. Keys prevent prior oracle cases' internal controller state from
leaking into these two cases. Both have zero scroll extent and caret origin 0,0.
Command passed:
`/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart run tool/flutter_text_field_oracle/generate.dart /Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter`.
This is Flutter reference evidence, not proof that Natively hint movement is fixed.

## Android rebuilt-app focus verification — September 25, 20:25

Stopped only the previous app run, leaving emulator-5554 running, and rebuilt via
`../../bin/natively run -d emulator-5554 -t lib/multiline_paste_acceptance_main.dart`
from `example/counter`. New process 9298, run session 10682.
Tapped the fixed multiline field, typed `t` with Gboard, tapped Switch 5 → 1,
typed `y` without retapping the editor, tapped Switch 1 → 5, and typed `u` without
retapping. Keyboard remained visible, its action changed Done/Return appropriately,
and the field displayed `tyu` with its caret at the end. No crash occurred.
Screenshots: `/tmp/natively-focus-switch-one.png`,
`/tmp/natively-focus-switch-five.png`, `/tmp/natively-focus-switch-typed.png`.
This verifies this short-text focus/IME transition, not range/composition retention,
large-paste selection, iOS behaviour, or the separate hint-baseline issue.

The isolated iOS Simulator remained visible but CUA coordinate taps still failed
with `windowNotFoundAtPosition`. Selecting Window → Move to Built-in Retina
Display succeeded, but a fresh screenshot-based field tap failed again. Neither
tap changed a field; no iOS manual acceptance is claimed from this attempt.
Both simulators remain open; only the isolated window's display placement changed.

## Android attachment focus fix — September 25, follow-up

`NativelyEditText` now defers a detached focus command to `onAttachedToWindow`.
This keeps the actual Android focus gain after listener registration and hierarchy
insertion. A subsequent false command or cleanup cancels the pending request.
No differ ordering, ABI, editing-state replay, or traversal policy changed.

The retained-sibling replacement regression passes. Added cancellation/cleanup
coverage; two older focus tests now attach editors to an Activity instead of
asserting focus on detached views (their existing state assertions remain).
`./gradlew testDebugUnitTest` passed all 104 tests; log
`/tmp/natively-focus-attachment-full-v3.log`. The repeat after adding Activity
cleanup also passed: `/tmp/natively-focus-attachment-final.log`. The rebuilt real-app
5 → 1 → 5 keyboard test is still pending; this is not runtime acceptance.

Existing abstractions inspected: `NativelyEditText.setNativeFocus`, native View
attachment lifecycle, host event registration/dispatch, and canonical NativeDiffer
ordering. No new abstraction was necessary. No public Flutter API changed.

## Android replacement focus regression — September 25, 20:15

Strengthened `testReplacementEditorRetainsFocusAfterInsertion` with a retained
focusable sibling and native focus-event capture. The first revised batch was
rejected because it omitted unregistering the removed editor's event; corrected
the test to follow canonical teardown. Registration of the replacement listener
must follow properties, as `NativeDiffer` orders those mutations.

With that valid ordering, the test now reproduces an observable divergence:
replacement 942 has native focus, but the registered event sequence is only
`[(939, true), (939, false)]`. Removing the old editor focuses sibling 939;
the replacement acquires focus before its event listener is registered. Thus
Dart can observe no focused client even though the replacement is focused.
The regression deliberately fails its logical-observation assertion; do not
count the native `hasFocus()` assertion alone as sufficient evidence.

Command: `./gradlew testDebugUnitTest --tests
com.natively.android.NativelyAndroidHostTest.testReplacementEditorRetainsFocusAfterInsertion`
from `example/counter/android`. Log `/tmp/natively-replacement-sibling-test.log`.
No production fix for this regression has been applied yet. Investigate applying
focus only once the replacement is attached/listening, using native lifecycle
ownership without weakening canonical differ ordering or replaying editing state.

Task authority: the user-provided multiline goal dated September 25, 2026.
This record is evidence and a checklist, not a replacement for that goal.

## Bottom-spacing evidence — September 25, 19:51

- Implemented minimum-height surplus distribution in the existing
  `IntrinsicLeafLayoutNode` / `_TextFieldElement` path. Only space introduced
  by the minimum field height is split between the native top/bottom insets;
  reserved min/max-line capacity and parent-imposed expansion are not centered.
  Constraint-only changes mark native properties dirty without replacing the
  editor or changing commanded text/selection/composition/focus properties.
  No new abstraction, native editor, or ABI property was introduced.
- Regression command `dart test packages/natively_layout/test
  packages/natively_widgets/test/text_field_test.dart
  packages/natively_widgets/test/form_autofill_test.dart` passed **356 tests**.
  Log: `/tmp/natively-surplus-final-dart-tests.log`. New cases cover balanced
  surplus, constrained height, reserved lines, and retained editor properties.
  These are not evidence that the fixed-five/single-line hint baseline shift
  has been fixed.
- Hot-reloaded the running Android acceptance app and captured
  `/tmp/natively-surplus-after.png`. Long-press selected a word in the growing
  field; an outer drag dismissed the keyboard and exposed native handles/menu
  (`/tmp/natively-spacing-scrolled.png`). This is not a successful keyboard-up
  scrolling test or a one-line spacing verification. Both devices remain open;
  the form's user-supplied keyboard padding is unchanged.
- Used Android's native overflow menu → Select all → Cut on the growing field.
  It shrank from its capped five-line viewport to one line and restored the
  hint (`/tmp/natively-spacing-empty.png`). The hint is visually balanced
  inside the one-line field. The adjacent field's label says two-line minimum,
  but subsequent source inspection found `minLines: 1`; that label must not be
  used as evidence of the running configuration. This verifies
  empty-state shrink/hint restoration on Android, not typed one-line spacing
  on both platforms or the iOS type-transition hint baseline.
- Tapped the cleared growing field and typed `t` using the Android onscreen
  keyboard. `/tmp/natively-spacing-typed.png` shows the hint replaced by text,
  the same one-line field height, and visually balanced vertical placement.
  Keyboard remains visible. This is a single-character Android check only.
- Relaunched the acceptance app on the already-booted isolated iOS simulator
  after confirming the old run session had exited with Lost connection.
  Build/install/launch succeeded (session 57834). The new form screenshot shows
  balanced empty growing hints. A subsequent coordinate focus attempt failed
  with CUA `noWindowsAvailable`; no typing verification follows from that
  attempted click. Devices were not restarted.

- Added and ran UIKit diagnostic
  `testSingleAndMultilineMinimumHeightPlacementEvidence` on the already-booted
  isolated iOS 26 simulator. Native font 16 has lineHeight 19.09375, leaving
  4.90625 points in a 56-point field after 32 points of configured insets.
  The multiline hint is positioned at y=16 (within floating-point tolerance).
  The single-line caret query returned an internal-looking origin (0, 1.3333),
  so it does **not** establish a comparable visible baseline; do not use those
  caret origins to claim the hint shift measured or fixed. A first run failed
  an exact floating-point equality; the corrected tolerance passed.
  Command: `xcodebuild -workspace Runner.xcworkspace -scheme Runner
  -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36'
  -parallel-testing-enabled NO
  -only-testing:RunnerTests/RunnerTests/testSingleAndMultilineMinimumHeightPlacementEvidence
  test CODE_SIGNING_ALLOWED=NO` from `example/counter/ios`.
  Log: `/tmp/natively-placement-evidence-v2.log`. This is a native diagnostic,
  not manual app acceptance. No production framework code changed.

- The user's `ScreenRecording_09-25-2026 19-52-47_1.MP4` also
  demonstrates a hint-position shift during the empty editor's 1/5 toggle.
  Source inspection identifies different placement paths: the single-line
  `placeholderRect` supplies the entire inset bounds to UITextField, whereas
  `NativelyTextView.refreshPlaceholder` places a size-to-fit UILabel directly
  at `textContainerInset.top`. Intrinsic layout can enlarge the outer box to
  its minimum height without distributing the additional space into native
  insets. Thus equal configured padding alone does not establish equal visible
  hint position. This is a candidate explanation, not a measured UIKit
  baseline comparison or a verified fix.
- Existing UIKit coverage
  `testMultilinePaddingBeforeScrollingAndPlaceholderIndependence` checks a
  multiline label's origin and padding-induced caret displacement. It does
  **not** compare single-line/multiline hint baselines or minimum-height
  surplus. Add that comparison before claiming the toggle alignment fixed;
  preserve top alignment and reserved line capacity in fixed multiline fields.

- Follow-up independent Android EditText test compares actual native line
  bottoms with measurement-host output at font 16, density 2: one line 19dp,
  two lines 38dp, five lines 95dp, matching within rounding tolerance. The
  one-line outlined field's 56dp minimum therefore adds 5dp beyond its 19dp
  line and 16dp top/bottom insets. A top-aligned native editor leaves that
  surplus below the line. This establishes a minimum-height discrepancy in
  the Android test environment, not yet a complete two-platform fix.
  Command passed: `./gradlew testDebugUnitTest --tests
  com.natively.android.NativelyMeasurementHostTest.testMultilineMeasurementMatchesEditTextLineViewport`
  from `example/counter/android`. No production code changed.

- Captured every form field with the keyboard hidden on both platforms:
  `/tmp/natively-spacing-ios-1.png` and
  `/tmp/natively-spacing-android-all.png`. Android's transition button restored
  the fixed editor to five lines; no device was closed or restarted.
- Added 27 outlined multiline geometry cases to the existing Flutter oracle:
  fixed five lines, minimum one/two, content one/five/seven, padding default/
  zero/12. Ran `dart run tool/flutter_text_field_oracle/generate.dart
  /Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter` successfully.
  SDK metadata verified Flutter 3.47.2 / Dart 3.13.2 before generation.
- One-line growing default-outline Flutter geometry is height 56, editable
  height 24, top/bottom 16. Explicit zero padding yields height 48 and balanced
  top/bottom 12 due to the minimum container height. Five lines with default
  padding yield height 152, editable height 120, top/bottom 16.
- Natively's intrinsic layout takes the maximum of minimum field height and
  measured content plus padding. Its multiline native inset application uses
  the requested padding directly. Investigate distribution of minimum-height
  surplus, rather than globally reducing padding. Root cause is not yet fully
  proven against native runtime metrics. No production fix in this step.
- The user's form keyboard padding remains unchanged. Overall goal and manual
  iOS selection-handle acceptance remain incomplete.

## Confirmed current implementation problems

- `TextField._configureIntrinsicLayoutNode` measures live multiline content even
  when `maxLines` defines a fixed viewport. Both `_handleControllerChange` and
  `_handleHostEdit` update `IntrinsicLeafLayoutNode.content`. Its setter calls
  `markNeedsLayout` for every distinct string. The secondary line sample provides
  a minimum height but does not prevent this invalidation or measurement.
- `_TextFieldState.build` always uses `ValueKey('TextField.editor')`.
  `_NativeTextEditor` therefore remains compatible when its `viewType` changes
  from `UITextField` to `NativelyTextView`. The native differ correctly rejects
  the retained ID's incompatible type. Replacement must occur above the differ.
- Replacing that child by key alone is insufficient: `_TextFieldElement.unmount`
  clears observed focus and releases the root's focus client. Focus transfer
  must be explicitly tested along with preservation of the parent's controller.
- `TextField.viewType` rejects multiline hints, and property projection emits
  placeholder properties only for single-line editors. Native admission and
  application must be extended together with the public API.
- `minLines` is absent from the public API and classified as deferred in the
  current API audit. Its admission needs updated baseline audit and conformance
  evidence, not just constructor forwarding.

## iOS coordinate-space investigation

`NativelyTextView.layoutSubviews` calls `anchorDecorationToViewport`, which sets
the decoration planes and mask frames to `view.bounds`. Separately,
`applyDecorationLayers` uses that same rectangle for the plane frame, nested
decoration frames, and paths. With a scrolled bounds origin, those are different
coordinate spaces: plane frames live in the owning layer, while child geometry
lives inside the plane. The implementation also lacks an explicit disabled-action
transaction in the anchoring helper. These are concrete inspection findings;
whether either causes the reported jitter or detached handles still requires
native regression tests and the required live large-paste reproduction.

The host's frame mutation also reruns `applyDecorationLayers`. No claim is made
yet that each layout invalidation produces a frame mutation: the native differ's
unchanged-frame suppression must be measured independently.

## Existing abstractions inspected

- `TextField`, `_TextFieldState`, `_NativeTextEditor`, `_TextFieldElement`:
  configuration, retained logical state, editor identity, editing events.
- `FocusNode` / `FocusClient`: attachment, pending requests, focus observation.
- `IntrinsicLeafLayoutNode`: native measurement inputs and invalidation.
- `NativelyTextView`, `NativelyEditText`: platform editor ownership.
- `NodeDecorationState`, `applyDecorationLayers`,
  `anchorDecorationToViewport`: retained native decoration geometry.

Module ownership: widgets owns sizing policy and compatible editor lifecycle;
layout retains platform-independent intrinsic measurement; each native host owns
its editor configuration, placeholder, decoration coordinate conversion, and
platform editing/scrolling behavior. No differ or ABI relaxation is planned.

Reason a new abstraction is necessary: none established. Extend existing owners;
the goal explicitly permits an iOS placeholder UILabel owned by the UITextView.

## Acceptance evidence still required

- Complete pre-implementation reading and pinned-baseline API audit.
- Tests for fixed sizing without edit-driven invalidation, all min/max cases,
  hint visibility, Android top/horizontal gravity, replacement/focus/controller
  preservation, and absence of native editing-state replay.
- Native layer geometry tests at nonzero scroll offsets, including reapplication
  while already scrolled, without replacing or manipulating native selection.
- Launch and operate both platforms. On iOS, reproduce large paste, internal
  scrolling, caret movement, word selection, dragging both handles, larger-range
  replacement, second paste, and deletion. Automated assertions alone do not
  satisfy this acceptance condition.
- Manually verify growing fields, hints, keyboard/focus, Android top alignment,
  and focused `maxLines: 5 -> 1 -> 5` transitions on both platforms.
- Report exact commands/results, files, architecture decisions, intentional
  deviations, deferred behavior, and any remaining unverified requirements.

## First regression slice

Pre-implementation API audit for the next slice: complete `TextField` and
`TextFormField` constructors were rechecked from local Flutter tag `3.47.2`
(oracle checkout `/Users/binemmanuel/Projects/flutter-3.47.2-oracle`). The full
parameter classifications in `docs/API_FIDELITY.md` remain applicable except
`minLines`, now being implemented rather than deferred. It is nullable, defaults
to null, requires positive values, and cannot exceed a non-null maximum.
`expands` remains deferred. The native mapping is existing intrinsic measurement
plus platform-owned internal scrolling, not a new renderer. Final admission and
surface ledger updates await verification.

Fixed multiline fields now measure their configured line sample as primary
content. Live content updates invalidate intrinsic layout only for growing
multiline fields (bounded min/max and unbounded configurations). This extends
the existing widget sizing policy without changing layout ownership or ABI.

Added separate controller/native-event regression tests using 10 and 10,000
characters. Both initially failed because `needsLayout` became true. Following
the change, they assert no invalidation, no additional measurement, and unchanged
frame/native ID. `dart test test/text_field_test.dart` from
`packages/natively_widgets` passes all 43 tests. This is not evidence that the
reported UIKit scrolling/selection failure is fixed; live testing remains open.

## Subsequent regression evidence

- Added minLines validation, bounded growth/shrink and unbounded growth for both
  public wrappers, using regenerated Flutter 3.47.2 oracle geometry.
- Keyed the internal editor by native type; focused 5 -> 1 -> 5 widget regression
  preserves logical editing state while replacing native IDs above the differ.
- `dart test --reporter=expanded` in `packages/natively_widgets`: 315 passed.
- `dart test --reporter=compact` in `packages/natively_layout`: 280 passed.
- `dart analyze lib/src/text_field.dart lib/src/text_form_field.dart test/text_field_test.dart`
  in the widgets package: no issues.
- `./gradlew testDebugUnitTest --tests com.natively.android.NativelyAndroidHostTest.testFixedMultilineEditorKeepsNativeScrollableOverflowInSameView`
  in `example/counter/android`: passed. Multiline creation now uses TOP gravity;
  the test checks that horizontal centering retains TOP.
- Extended the iOS decoration regression to reapply decoration while bounds has
  a 48-point scroll origin. Before the fix the nested border frame incorrectly
  had y=48 instead of local y=0. Outer planes now use viewport coordinates and
  paths/children use zero-origin coordinates. Decoration transactions disable
  implicit Core Animation actions without touching editor selection or offset.
- `swift test` in `native/ios`: 65 passed after the coordinate fix. These run
  through the macOS host substitutes, not UIKit simulator runtime evidence.

Multiline placeholder implementation now projects the existing placeholder
properties for both native editor types. UIKit owns a non-interactive,
non-accessibility UILabel inside NativelyTextView; it uses text-container insets
and line-fragment padding, updates on native text changes/programmatic text and
layout, and does not change editable text or selection. Android uses its existing
EditText hint mapping. Independent hint styling uses the existing style resolver.
No new framework class or transport property was introduced.

- `dart test test/text_field_test.dart`: 52 passed after hint projection changes.
- `swift test`: 66 passed, including placeholder text separation.
- `xcodebuild -workspace Runner.xcworkspace -scheme Runner -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO`
  in `example/counter/ios`: BUILD SUCCEEDED, compiling the actual UIKit source.

Placeholder visibility/style/padding/undo checks in UIKit and the required live
platform scenarios remain open. Build success is not runtime verification.

## First live large-paste reproduction

Launched on iPhone 17 Pro / iOS 26.0 (A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B)
using `natively run` with a PTY. Expanded FormScreen to expose fixed-five,
1-to-5 growth, min-two hint, and a 5/1 transition button. An initially
unconstrained Button failed layout; bounded it in a 50-point SizedBox and
restarted successfully.

Pasted 150 numbered paragraphs (approximately 26 KB) via the simulator's paste
interaction into the fixed-five field. Text visibly escaped below the editor
and overlapped the type-toggle button and other fields. Scrolling was attempted
inside the editor. This is a FAILED acceptance result, not a verified fix.

Inspection found that applyDecorationLayers reset clipsToBounds to false when
no explicit decorative clip existed, disabling UIScrollView/UITextView's native
viewport clipping. The correction retains clipping for UIScrollView; a UIKit
regression assertion was added. Simulator regression and repeat large-paste
verification are in progress. Selection-handle dragging is not yet verified.

The real UIKit `testFixedMaxLinesUsesUIKitViewportAndNativeScrolling` passed
using xcodebuild on the iPhone 17 Pro simulator. Relaunch after the clipping
correction showed text contained within the editor, but the repeat paste did
not insert the intended test payload (simulator pasteboard contained unrelated
launch output). Do not count that as the required repeated 150-paragraph paste.
A subsequent native typeText attempt reached approximately paragraph 50 before
the UI tool timed out. It is not evidence of completed paste/handle verification.

User clarified that explicit contentPadding is wrong even before scrolling.
Added UIKit `testMultilinePaddingBeforeScrollingAndPlaceholderIndependence`
using asymmetric 24/18/30/22 insets, empty hint, short text, caret origin and
independent hint font. It passed on the real iOS 26 simulator via xcodebuild
(`-only-testing:RunnerTests/RunnerTests/testMultilinePaddingBeforeScrollingAndPlaceholderIndependence`).
The test compares caret displacement with an undecorated UIKit UITextView;
UIKit's caret can overhang its line by one point, so an absolute caret-edge
expectation would incorrectly constrain native editing geometry.
The Android counterpart `testMultilinePaddingAndHintBeforeScrolling` also passed
via `./gradlew testDebugUnitTest --tests com.natively.android.NativelyAndroidHostTest.testMultilinePaddingAndHintBeforeScrolling`.
Its assertions use the host's explicitly configured 2x density, not Robolectric's
separate resource density. These isolated tests verify short-text and hint
insets; they do not resolve the user's reported runtime padding failure.
Also queued the user's requested
follow-up: tapping a field obscured by an already-open keyboard must reveal the
editing area on both platforms after multiline work is complete.

## Controlled runtime follow-up

Rebooted the iPhone 17 Pro simulator after it was found shut down. Relaunched
the example with `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`.
Short text starts at the same visible inset as the empty hint. The external
paste helper continued inserting stale simulator clipboard contents, so typed
eight controlled paragraphs and used native select-all/copy/paste to double
the payload repeatedly. Accessibility confirmed 16 copies of the eight-paragraph
seed (128 paragraphs). This is now verified large-paste evidence.

The outer frame remained visually unchanged and text was contained. However,
after UIKit automatically revealed the trailing caret, text reached the top
border: textContainerInset is document padding, not persistent viewport padding.
This occurs before a manual scroll gesture and is not covered by the short-text
inset tests. Do not claim the user's padding issue resolved.

Double-tap word selection showed handles attached to the word. A leading-handle
drag attempt dismissed the selection rather than extending it, so both-handle
dragging remains unverified. Scroll/drag attempts did not visibly change the
document offset and cannot count as successful internal-scroll verification.

The populated 5 -> 1 -> 5 toggle did not crash and retained all 128 paragraphs,
but the final multiline accessibility value and rendered text had spaces where
paragraph breaks previously existed. This is a failed logical text-preservation
check; a real UIKit regression now isolates programmatic single-line text
assignment to identify where normalization occurs.

## Android touch-scroll follow-up

The outer `NativelyScrollView` intercepted the first vertical MOVE beyond touch
slop before the native editor could scroll. The earlier overflow test exercised
`bringPointIntoView`, not touch dispatch, and therefore missed this failure.

Existing abstractions inspected:
- `NativelyEditText`, including input type, native movement and editing callbacks.
- `NativelyScrollView` touch interception and deferred keyboard work.
- `NativelyViewGroup` hierarchy/geometry and existing host overflow tests.

Reason a new abstraction is necessary: none. The existing Android editor now
requests standard ancestor non-interception on DOWN when multiline, enabled,
and vertically overflowing. Android EditText still handles all scrolling,
selection, caret and touch thresholds. UP/CANCEL releases the request. The outer
scroll host clears touch tracking on terminal dispatch even when a descendant
has suppressed interception. There are no Dart, ABI, measurement, editor
identity, layout-ownership, or public API changes.

Added `testMultilineTouchScrollInsideOuterScrollView` with 100 paragraphs and
native hierarchy MotionEvent dispatch. It failed before the fix and passed
afterwards. It covers both scroll directions, a cancelled editor gesture,
subsequent outer scrolling, short-content outer scrolling, stable text and
retained editor identity.

Commands (from `example/counter/android`):
- `./gradlew testDebugUnitTest -x compileFlutterBuildDebug --tests com.natively.android.NativelyAndroidHostTest.testMultilineTouchScrollInsideOuterScrollView`
- `./gradlew testDebugUnitTest -x compileFlutterBuildDebug --tests com.natively.android.NativelyAndroidHostTest --tests com.natively.android.NativelyScrollbarTest` — 62 tests passed.
- `./gradlew testDebugUnitTest -x compileFlutterBuildDebug` — passed.

Excluded the unrelated Flutter assemble task for native JVM tests because it
waited on the user's active Flutter startup lock. Only the agent-owned waiting
test invocation was stopped; user run sessions and emulator/simulator processes
were left untouched. UI automation still does not expose the Android emulator
window, so live/manual verification of this patch is pending. These Robolectric
tests are not emulator interaction evidence; no updated app was installed.

Flutter API verified: no new public API; native interaction repair under the
existing TextField/TextFormField audit.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: native EditText retains an overflowing editor gesture
for its full duration, including its boundary; no synthetic edge hand-off or
custom text-scrolling physics. Manual platform comparison remains pending.

## User decision and isolated UIKit normalization evidence

On September 25 the user declined the proposed stationary native wrapper and
said the current implementation was acceptable. ADR-0021 now records that
proposal as declined. Keep the single-editor structure and document-inset
semantics; do not treat this as a waiver of other completion requirements.

Fresh checks: `swift test` in `native/ios` passed all 66 host-level tests.
`dart test test/text_field_test.dart test/form_autofill_test.dart` in
`packages/natively_widgets` passed all 72 tests. These are not substitutes for
UIKit or manual interaction tests.

Created the separate simulator `Natively-Multiline-Isolated`, UUID
`D2BC2496-8D23-4700-BB85-23C9BDD3ED36`, to avoid interfering with the user's
booted iPhone 17 Pro Max (`BE4D4887-638A-4E77-953C-390C16B6131A`). Both were
confirmed booted during the run. No user device was shut down or restarted.

Command from `example/counter/ios`:
`xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testUIKitTextInputReplacementRetainsParagraphBreaks test CODE_SIGNING_ALLOWED=NO`

The new real UIKit probe failed: `UITextInput.replace(_:withText:)` converted
the two newline characters to spaces, just like the previously tested `text`
and `attributedText` setters. This uses a plain UITextField, without Natively
delegates or bridge callbacks. The remaining paragraph-preservation failure is
therefore not solved by switching native assignment APIs. No production
normalization override or shadow text-editing model was introduced. The failing
probes and original host regression remain visible pending a compatibility
decision; do not report all UIKit tests passing.

## Accepted platform normalization (September 25)

The user explicitly accepted each platform's native newline behavior. Do not
force Android to discard line breaks just because UIKit normalizes them.

### Normalization regression verification

After that decision, the three UIKit paragraph-preservation probes were updated
to assert the accepted single-line normalization contract. The Natively host
case also compares its result against a separate plain `UITextField`; the two
UIKit assignment probes assert the independently observed space-separated text.
No production editing or scrolling code changed.

On September 25, all three selected tests passed on iOS 26.0 simulator
`D2BC2496-8D23-4700-BB85-23C9BDD3ED36` with this command from
`example/counter/ios`:

```sh
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testSingleLineEditorUsesNativeParagraphNormalization -only-testing:RunnerTests/RunnerTests/testUIKitAttributedAssignmentNormalizesParagraphBreaks -only-testing:RunnerTests/RunnerTests/testUIKitTextInputReplacementNormalizesParagraphBreaks test CODE_SIGNING_ALLOWED=NO
```

Result: 3 tests, 0 failures. This supersedes the unresolved normalization-test
status above, but does not establish full-suite or manual-interaction completion.
Large-paste selection-handle dragging and the required Android manual scenarios
remain unverified. The user's working ListView padding was left untouched.

### Partial interactive iOS evidence (September 25, 18:29–18:31)

The user authorized testing their running iPhone 17 Pro Max simulator. Using
native accessibility controls, entered 40 numbered paragraphs in the fixed
field. The accessibility value contained all 40 paragraphs. Captured views kept
the same outer field frame; two exposed `Scroll Up` actions moved the visible
text from paragraphs 38–40 to 34–37 and then 31–34 without moving the decoration.
This verifies accessibility-driven internal scrolling, not touch dragging or
absence of transient animation jitter.

The tool's initial paste inserted stale simulator clipboard contents instead
of the requested payload. That was replaced using controlled typing, so this
does not count as the mandatory large-paste test.

Activated the example's 5 → 1 → 5 button with the populated field. The view
changed to single-line and back to multiline and remained usable. The visible
native text normalized paragraph breaks to spaces at the single-line boundary.
This is interactive rebuild evidence, not a hot-reload test or a runtime-log
assertion that no exception was emitted.

Entered three, then five, then seven lines in the minLines: 1 / maxLines: 5
field. Captured outer heights grew through three and five lines; the seventh
line retained the five-line outer height and scrolled text internally. Touch
selection/handle dragging remains unverified: coordinate gestures still fail
with `windowNotFoundAtPosition`. Neither simulator was closed or restarted.

At 18:32, exercised the two-line hint field using accessibility focus and native
keyboard input: typing `Hint visibility test` hid the hint; Select All + Backspace
restored it; Command-Z restored the selected text and hid the hint; Command-Shift-Z
cleared the text and restored the hint again. Both selection handles were visible
attached to the short selected text after undo. This does not verify dragging
handles or selection geometry during large-text overflow. Left this field empty.

At 18:33–18:34, used accessibility activation of the actual onscreen keyboard
keys (not hardware text injection) in the hint field: `t`, `e`, `s`, `t`, Return,
`a`, Delete, Delete. The observed value progressed to `test\n`, then returned to
`test`; the caret moved to the second line on Return and back on newline deletion.
Focused Email and activated the onscreen Next key: the caret transferred to
Password and its Done key appeared. Activated Done: the keyboard disappeared and
no caret remained visible. This covers the current example's Email → Password
path only, not Previous, disabled/removed traversal, or Android. Left `test` in
the hint field and did not close or restart the user's simulator.

### Android relaunch and broader UIKit verification (September 25)

With the user's permission, force-stopped the two application tasks reported by
Android (`com.example.box_center` and `com.natively.counter`), then ran
`../../bin/natively run -d emulator-5554` from `example/counter`. Build, install,
and Dart VM service startup succeeded. The emulator was not stopped. Computer-use
inventory still did not expose its window; this is launch evidence only, not
onscreen-keyboard or touch-scroll verification.

Started the full `RunnerTests` target on isolated simulator
`D2BC2496-8D23-4700-BB85-23C9BDD3ED36` with:

```sh
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests test CODE_SIGNING_ALLOWED=NO
```

Observed passes include fixed multiline viewport/native scrolling, multiline
padding/placeholder independence, native styling, native text-input events,
retained Next/Previous focus, and sibling-hierarchy identity. The broader run
is not green: canonical-counter readiness timed out and the flex fixture failed
with `unsupportedVersion`. The latter embeds an ABI-version-2 binary batch;
the former expects the canonical counter whereas the current main launches
`FormScreen`. Neither failure has been repaired or waived. The process remained
live after starting the selectable-text/clipboard test, so final totals are
pending. Do not interpret these automated passes as manual interaction evidence.

The full run subsequently completed with exit 65: 25 test cases, 10 assertion
failures across the canonical-counter, flex, and stack cases. Stack also embeds
an obsolete binary fixture rejected as `unsupportedVersion`. Result bundle:
`/Users/binemmanuel/Library/Developer/Xcode/DerivedData/Runner-aktswxpnlemtlhglitkezccizsxy/Logs/Test/Test-Runner-2026.09.25_18-38-42-+0100.xcresult`.

The clipboard pause was an actual iOS paste-permission dialog. A process sample
showed the test waiting inside `UIPasteboard.items`; the simulator screenshot
then exposed the prompt. Clicking Allow Paste let the test pass. The final
native selection-ownership and all three newline-normalization cases also
passed. Coordinate clicking worked on the isolated simulator in this check,
so retrying manual gestures there is now appropriate. This does not establish
that Android control or iOS selection-handle dragging works.

### Isolated simulator onscreen-keyboard retry (September 25, 18:49–18:50)

Used Simulator's I/O → Keyboard → Toggle Software Keyboard, then clicked the
actual onscreen `t`, `e`, `s`, `t`, and Return keys in the growing field. The hint
disappeared, `test` appeared, and the viewport grew from one to two lines. Three
further `t`/Return pairs were entered using those same keys. The editor grew,
but its bottom/caret extended behind the keyboard, so this observation does not
verify the final five-line cap or internal overflow scrolling.

A touch-drag attempt in the form's right margin and a separate scroll-tool
attempt produced no visible movement. An earlier drag inside the fixed field
also produced no visible movement. These are failed verification attempts,
not evidence that native scrolling passes; gesture delivery remains uncertain.
The fixed field's earlier bulk keyboard-injected sample contained corrupted
paragraph separators (`ř`) and was not a verified native paste. Its topmost
visible text straddled the top border in the screenshot; clipping/padding
correctness is therefore not established by this run. No production code or
user form padding was changed during this retry.

At 18:51–18:52, entered the remaining `t`/Return pairs using onscreen keys to
reach seven logical lines, then hid the software keyboard via Simulator's menu.
The growing field was approximately 254 screenshot pixels high, the same as
the fixed five-line field; its initial `test` line had scrolled out of view.
This supports the bounded height and native caret-following overflow behavior,
but not touch scrolling. Double-clicking text in the fixed field displayed a
selected range, two attached native handles, and the native Cut/Copy/Paste menu.
Dragging the trailing handle collapsed selection to a caret rather than visibly
extending it. Successful handle dragging remains unverified.

Read-only inspection confirmed decoration application preserves
`clipsToBounds` for UIScrollView subclasses and disables implicit layer actions
when anchoring decoration to the scrolling bounds. A partially visible line at
the viewport edge alone does not prove clipping is disabled. No clipping patch
was made on the basis of the screenshot.

### Native large-paste retry (September 25, 18:53)

Created an unsaved TextEdit document containing forty newline-separated
paragraphs, each `Paragraph N: Native editing keeps selection and scrolling under
platform control.` Verified the full source through TextEdit accessibility,
then selected all and copied using native keyboard commands. In the isolated
iOS fixed field, double-clicked a word and tapped Paste in the iOS editing menu.
The selected range was replaced with the sample; the screenshot showed clean
paragraphs 38–40 on separate lines and the insertion caret at the pasted end,
followed by the remaining original suffix. The outer field border stayed at
the same position and size. This is actual native large-paste evidence, unlike
the earlier bulk keyboard injection. It does not establish touch scrolling,
both handle drags, or absence of transient jitter during the paste animation.

The temporary TextEdit document remains unsaved, and the clipboard now contains
the test sample. No repository production files or simulator lifecycle were
changed. Read-only review of the unrelated UIKit failures confirmed the two
embedded ABI-2 batches and canonical-screen assumption; assertions were not
weakened or failures waived.

### Android adb interaction resumed (2026-09-25, 19:04–19:06)

User explicitly authorized adb taps and swipes. Launched the installed counter
activity on the already-running emulator-5554; no emulator/simulator restart.
Tapped Gboard letters to enter `test` in Email, then its Next key. Password
keyboard appeared; tapping its Done checkmark dismissed the keyboard.
Focused the growing (second-to-last) editor. An outer margin swipe dismissed
the keyboard; the example explicitly uses `keyboardDismissBehavior: .onDrag`.
This is not proof of outer scrolling with the keyboard remaining open.

In the fixed five-line editor, tapped eight `t` keys and seven Return keys.
Text overflowed while the border remained at the original five-line geometry.
Added an `e` marker using Gboard. Slow internal swipe attempts moved the caret
or exposed the native selection menu, so those are not recorded as successful
scroll verification. Subsequent 200ms swipes visibly changed the marker's
vertical position inside the stationary border, with the keyboard still open.
Screenshots: `/tmp/natively-android-scroll-marker.png`,
`/tmp/natively-android-fast-swipe.png`,
`/tmp/natively-android-reverse-swipe.png`.
These are limited overflow interaction evidence, not completion of large-paste,
selection-handle, growth, transition, or transient-jitter verification.
No production code or user padding was changed in this session.

### Android native transition and copy/paste (2026-09-25, 19:07–19:09)

Tapped the example switch 5 → 1 → 5. The field shrank and expanded without a
visible crash and the eight-line text/`te` marker returned. This was not a
focused-transition verification (the growing field had focus before switching).
Screenshots: `/tmp/natively-android-transition-one.png` and
`/tmp/natively-android-transition-back.png`. Single-line rendering retained
multiline content rather than normalizing it; do not infer text loss from the
clipped single-line screenshot.

Long-pressed the fixed editor, tapped Select all then native Copy. Long-pressed
the empty growing editor and tapped native Paste. The eight-line clipboard
content appeared and the hint disappeared. After hiding the keyboard using its
onscreen down chevron, the growing field had the same five-line outer height
as the fixed field. Evidence: `/tmp/natively-android-grown-paste.png` and
`/tmp/natively-android-grown-no-keyboard.png`.

Observed incomplete behavior: after paste grew the editor, its bottom/caret
remained occluded by the keyboard. Read-only inspection shows reveal scheduled
on focus/inset changes, while growing content changes update intrinsic content
without scheduling a post-layout reveal. This is a lead, not a proven complete
root cause. No scrolling or padding implementation was changed. Both-handle
dragging, large Android paste, focused transitions and incremental growth still
need verification.

### Android selection interaction (2026-09-25, 19:10–19:11)

Long-pressed the `te` marker in the overflowing fixed editor. Native selection
handles appeared. A plain 400ms swipe on the trailing handle did not change
the selection. `input touchscreen draganddrop 180 1230 230 1395 1000`
extended it from `te` through the following newline and `t`.
A leading-handle drag toward the prior line did not change the range; a second
drag (`75 1230` to `90 1350`, 1500ms) advanced the leading boundary by one
character, leaving its initial `t` unselected. Both resulting endpoints stayed
attached to the highlighted text; no outer-border displacement was visible in
the before/after screenshots. This tests both handles with a short overflowing
sample, not the required large-paste stress scenario or transient jitter.

Tapped Gboard `t`: the selected multi-line range was replaced, leaving `tt`
with the caret after it. Tapped Gboard Backspace: it became `t`.
Evidence: `/tmp/natively-handle-start.png`,
`/tmp/natively-handle-dragdrop.png`, `/tmp/natively-leading-handle-two.png`,
`/tmp/natively-replaced-selection.png`, and
`/tmp/natively-selection-backspace.png`. No production edits or device
lifecycle operations were performed.

### Android hint follow-up (2026-09-25, 19:16)

Tapped the empty two-line hint field using adb, then tapped Gboard `t` and
Backspace. The hint disappeared for the non-empty value and reappeared when
empty. The two-line border remained at the same location in these screenshots:
`/tmp/android-hint-focused.png`, `/tmp/android-hint-typed.png`, and
`/tmp/android-hint-restored.png`. Focusing this field brought it above the keyboard.
This does not verify undo/redo or programmatic updates.

The attempted host-to-Android clipboard transfer did not work: Android's Paste
inserted the previous short sample, not the 40-paragraph TextEdit sample. Large
Android paste remains unverified. No production edits or device restarts.

### iOS stale fixture headers (2026-09-25, 19:18)

Updated the four Flex/Stack binary fixture header version bytes from 2 to 3 in
RunnerTests.swift. ADR-0021 adds ENSURE_VISIBLE in ABI v3; these fixtures use
unchanged create/frame/property/event/child commands. Payloads and all geometry,
identity, count and event assertions are unchanged. No host validation weakened.

Ran from example/counter/ios:
`xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testFlexNativeLayoutAcceptance -only-testing:RunnerTests/RunnerTests/testStackNativeLayoutAcceptance test CODE_SIGNING_ALLOWED=NO`

Result: 2 tests passed, zero failures, exit 0. Log:
`/tmp/natively-fixture-retest.log`. Full suite is not yet green: the canonical
counter test still needs a counter entrypoint rather than the user's FormScreen.
`git diff --check` passed. No emulator/simulator lifecycle operations performed.

### Canonical counter acceptance restored (2026-09-25, 19:20)

Existing abstractions inspected: CounterApp, Counter, native RunnerTests and the
FLUTTER_TARGET build setting. Added counter_acceptance_main.dart solely to launch
the existing CounterApp without changing the user's FormScreen main entrypoint.
No new framework abstraction or architecture was necessary.

The first dedicated-counter run reached the real counter assertions, then failed
at its independent UNREGISTER_EVENT vector's ABI-2 header. Updated that header
to ABI 3; payload and all assertions remain unchanged. The subsequent run passed
one test with zero failures, exit 0:

`xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testCounterUIKitRoundTripRetainsObjects test CODE_SIGNING_ALLOWED=NO 'FLUTTER_TARGET=/Users/binemmanuel/Projects/natively (antigravity)/example/counter/lib/counter_acceptance_main.dart'`

Working directory: example/counter/ios. Log:
`/tmp/natively-counter-retest-v3.log`. This verifies real button-to-Dart edits,
retained native objects, and no redispatch after unregister/reset. A combined
full-suite rerun remains pending. Isolated iOS app now has the counter test build;
FormScreen must be relaunched for further manual multiline tests. Devices remain
open; user's FormScreen/padding and normal main.dart were not edited.

### Combined UIKit suite (2026-09-25, 19:21)

Ran the same xcodebuild command with `-only-testing:RunnerTests` and
`FLUTTER_TARGET` pointing at counter_acceptance_main.dart. All 25 tests passed,
zero failures, exit 0. Log: `/tmp/natively-full-uikit-v3.log`.

For Android large-paste setup, added multiline_paste_acceptance_main.dart using
existing FormScreen, runApp and Clipboard services. It seeds and reads back a
140-paragraph system clipboard sample after bootstrap; it does not assign editor
text. Manual native-menu Paste and subsequent interactions remain required.
No framework abstraction was added. Normal main.dart and FormScreen unchanged.

### Android large paste and handles (2026-09-25, 19:22–19:25)

On emulator-5554, launched multiline_paste_acceptance_main.dart and inserted the
140-paragraph clipboard sample through the native Paste menu. Screenshot
`/tmp/android-140-native-paste.png` showed paragraphs 139–140 in the fixed field.
An adb internal downward swipe moved the viewport to paragraphs 136–138;
`/tmp/android-current-check.png` retained the same outer border and open keyboard.
Long-pressed Native in paragraph 137, dragged the trailing handle to extend through
keeps, then dragged the leading handle to the paragraph start. Both endpoints
remained attached in the resulting screenshots:
`/tmp/android-large-word-selection.png`,
`/tmp/android-large-trailing-handle.png`,
`/tmp/android-large-leading-handle.png`.
Tapped the onscreen t key; it replaced the selected range, as captured in
`/tmp/android-large-range-replaced.png`. These are settled screenshots, not proof
of absence of transient jitter. No production code changed in these interactions;
both devices remain open. iOS large-paste handle acceptance remains incomplete.

### Runtime continuation (2026-09-25, 19:26–19:29)

Android onscreen Backspace removed the replacement t from the large sample;
`/tmp/android-large-backspace.png` shows the surrounding text retained.
Focused the empty growing field and entered seven t lines with six onscreen
Return taps. Captures `/tmp/android-growth-1.png` through
`/tmp/android-growth-7.png` record the sequence. The later lines/caret became
occluded by the keyboard as the field grew. A margin swipe dismissed the keyboard
(the surface uses onDrag dismissal), exposing a five-line viewport in
`/tmp/android-growth-outer-scroll.png`. Native uiautomator hierarchy confirms
the exact seven-line text and bounds [60,1707][1220,2088], a 381px height equal
to the fixed five-line field. This is a remaining caret-visibility failure,
not an internal-scrolling pass. No broad scrolling changes were made.

Launched the clipboard acceptance entrypoint on isolated iOS using
`natively run -d D2BC2496-8D23-4700-BB85-23C9BDD3ED36 -t lib/multiline_paste_acceptance_main.dart`.
Native Paste inserted the large sample; double-click selected Native in paragraph
137 with attached handles. CUA drag attempts at both bulb and endpoint positions
did not demonstrate a changed selection extent; scroll/drag attempts did not
demonstrate internal movement. Those mandatory checks remain unverified.
Software keyboard was absent; shortcut and simulator keyboard-menu interaction
did not make it visible. App remains live in terminal session 54905.
No simulator/emulator was closed or restarted, and no framework code changed.

### Android focused transition check (2026-09-25, 19:34)

Used authorized adb taps on emulator-5554 in the existing running acceptance
app. Focused the populated fixed five-line field (keyboard visible in
`/tmp/android-transition-before.png`), then tapped the 5 → 1 button.
The replacement appeared at single-line height, but the keyboard disappeared.
`/tmp/android-transition-one.png` and native UI hierarchy
`/tmp/natively-transition-one.xml` show the replacement EditText unfocused
(all five editors reported focused=false). Refocused the single-line field and
tapped 1 → 5; the five-line control returned with sample text visible and
keyboard again absent (`/tmp/android-transition-back-five.png`). No crash or
Dart exception appeared in the live run session 86511 output. This is not a
focus-preservation pass: distinguish button interaction from replacement
lifecycle in the next regression check. Text equality and selection preservation
were not established by these screenshots; the hierarchy text is truncated.
No production code changed and neither device was closed or restarted.

### Focus-loss isolation (2026-09-25, 19:36)

Re-ran the existing Dart single-line-boundary lifecycle test: 1 passed using
`dart test test/text_field_test.dart --name 'single-line boundary replaces editor identity and preserves logical state'`
from packages/natively_widgets. That verifies logical state/property projection,
not real Android focus ownership.

Added `testReplacementEditorRetainsFocusAfterInsertion` to the existing Android
host JVM suite. It uses an Activity-attached root and applies replacement focus
before insertion, matching the canonical differ's property-before-insertion
ordering. The replacement retains focus and selection in this narrow test.
`./gradlew testDebugUnitTest --tests com.natively.android.NativelyAndroidHostTest.testReplacementEditorRetainsFocusAfterInsertion`
passes from example/counter/android. This does not reproduce or resolve the live
failure: the remaining suspects include the complete editor property sequence,
event delivery/rebuild interactions, and button interaction. Do not change focus
timing merely on the unproven assumption that insertion alone loses focus.
No production code changed.

### Expanded focus diagnostics (2026-09-25)

Extended the Android replacement regression with the editing configuration
properties in canonical alphabetical order (including keyboard type, read-only,
suggestions, capitalization, selection, text, and action). The same targeted
Gradle command passes; these properties do not reproduce the live focus loss
under Robolectric.

Added a controllerless ListView replacement test driven by native focus/edit
events, covering the example's internal controller/FocusNode ownership rather
than only externally supplied objects. It preserves text, selection and the
isFocused projection across 5 → 1 → 5; targeted Dart command
`dart test test/text_field_test.dart --name 'controllerless ListView editor'`
passes. Pending reveal microtasks are drained before test teardown. These are
diagnostic coverage additions, not proof the real-device failure is fixed.
The next isolation should exercise the real-device transition without the
button (or observe focus at button dispatch), since both lower-layer tests pass.

### Button-independent Android reproduction (2026-09-25)

Confirmed native focus=true on the five-line editor with uiautomator before
hot reload (`/tmp/natively-before-hot-reload.xml`, bounds
[60,1065][1220,1446]). Temporarily inverted only the example's maxLines expression
and sent lowercase r to the existing run session 86511. Hot reload succeeded
(239ms), but the IME hid and all editors became unfocused; replacement bounds
[60,1065][1220,1233] in `/tmp/natively-after-hot-reload.xml` confirm single-line
geometry. No button was tapped. Restored the exact original maxLines expression,
refocused the single-line editor using adb, and hot reloaded again (81ms).
The IME again hid on restoration to five lines. Therefore button interaction is
not required for this failure. Form padding and all other example code remained
unchanged; the temporary expression edit has been reverted. Both devices remain
open. Inspection also shows Element.deactivateChild unmounts synchronously, so
deferred disposal is not established as the cause. Next diagnostic must capture
the real replacement mutation/focus-event sequence rather than infer its cause
from the passing isolated tests.

### Runtime logical-focus inspection and scroll-host fixture (2026-09-25)

Used the existing Android VM service's read-only getObject API to inspect the
active session. Before a button-driven replacement the root's focused client was
a TextFieldElement with local focus=true. After replacing the focused five-line
editor with a single-line editor, the root's focused client was null; uiautomator
also reported every editor unfocused (`/tmp/natively-focus-diagnostic.xml`).
This confirms logical focus is cleared too, not just IME visibility. It does not
identify whether the initial replacement focus request was missing or a native
focus-loss event cleared it afterward. Source evaluation and source breakpoints
are unavailable in this runtime; neither attempt changed app state.

Extended `testReplacementEditorRetainsFocusAfterInsertion` to host the editor
under a real NativelyScrollView and measure/layout the attached container before
and after replacement. Command from example/counter/android:
`./gradlew testDebugUnitTest --tests com.natively.android.NativelyAndroidHostTest.testReplacementEditorRetainsFocusAfterInsertion`
passes (7s). Thus the scroll-host/layout fixture still does not reproduce the
live failure. No production implementation changed, and no emulator/simulator
was closed or restarted. Actual mutation/event sequence capture remains needed.

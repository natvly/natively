# Held keyboard reversal in the actual Chat application

7 November 2026. This extends the existing acknowledged-focus acceptance. It uses
normal `lib/main.dart` Chat on the approved iOS 27 simulator, not an independent
UIKit probe. The owner performed the continuous held gestures; automation did not
simulate reversal. No production source changed for this check.

## Newest messages: inspected

The owner confirmed completion of the requested gesture. The actual recording
contains several partial downward movements followed by reversal to the open
keyboard, plus complete dismissal and reopening. The composer and message viewport
follow the visible keyboard together in the inspected recording frames.

The [complete read-only trace and compact visual evidence](evidence/remaining/manual-keyboard/PROVENANCE.json)
retain provenance separately from historical evidence. Four clear cancellation
intervals have guide presentation top 609→772→609, 609→821.67→609,
609→847.33→609 and 609→801→609 points. Throughout those intervals:

- The same native editor address remains `0x1027e4e00`.
- Focus remains true, draft remains `Reversal draft`, selection remains `{14, 0}`.
- Guide-to-editor and editor-to-viewport presentation gaps remain exactly 2 points
  within floating-point error.

Across the full selected motion interval, 1,676 samples retain that editor, draft
and selection. Complete hides legitimately end focus; reopening restores it.
Samples include idle frames and are not a frame-rate or latency benchmark. No
marked text occurred, so these traces do not establish composing-IME acceptance.
The 33-second derived recording omits long idle portions of the original recording;
its transformation and the original movie hash are recorded, not substituted for
historical checksums. The contact sheet samples visible positions at 2 fps.
The geometry trace separately records the sampled positions and gaps used to
verify the reported reversals.

[Inspected newest motion](evidence/remaining/manual-keyboard/newest-motion.mp4)
and [motion sheet](evidence/remaining/manual-keyboard/newest-motion-sheet.png).

## Older reading position: inspected

The separate normal-app prerequisite passes in 25.319 seconds. It loads older
history, verifies the newest message is offscreen and opens the keyboard with
`History reversal draft`. The initial anchor is `Archive note 8: sounds good! 🌱`,
y190.3333. The owner confirmed completion of the continuous held reversal.

The inspected actual recording contains multiple downward/reversed gestures.
For example, keyboard-guide top follows 609→764.67→609 and 609→750→609 points.
Across the selected 1,599 trace samples, native editor `0x1047e4e00`, focus,
draft and selection `{22, 0}` remain unchanged. Both presentation gaps remain
2 points within floating-point error (maximum error 1.14e-13). The final screen
still has the software keyboard open and the complete draft focused.

The list scrolls with the owner's finger; offsets change and newer messages are
visible afterward. This recording establishes cancellation begun while reading
history, **not** an unchanged anchor across intentional user scrolling. The
separate incoming/prepend/theme checks establish retention when the user is not
scrolling; they are not replaced by this gesture result. No marked text occurred.

[Inspected history motion](evidence/remaining/manual-keyboard/history-motion.mp4),
[motion sheet](evidence/remaining/manual-keyboard/history-motion-sheet.png),
[before](evidence/remaining/manual-keyboard/history-before.png),
[after](evidence/remaining/manual-keyboard/history-after.png) and
[trace summary](evidence/remaining/manual-keyboard/history-summary.json).
The ledger retains the original movie hash and describes trimming/reencoding.

## Reproduction

Use normal Chat `lib/main.dart` and the read-only observer archived in the ledger.
The external Control project is a prerequisite; do not modify Counter/Xcode or
create a device. Its `testVisibleKeyboardPrerequisite` and
`testHumanHistoryPrerequisite` prepare newest/history positions respectively.
Run only the approved existing UUID, with parallel testing disabled:

```sh
xcodebuild test -project /tmp/natively-chat-ui/Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -collect-test-diagnostics never \
  -only-testing:ControlTests/ControlTests/testHumanHistoryPrerequisite \
  -resultBundlePath /tmp/chat-history-reversal-reproduction.xcresult
```

Record the simulator with `simctl io <approved-UUID> recordVideo <fresh-path.mov>`.
Have the owner drag down, reverse without lifting, then release; capture afterward
before moving the simulator. Stop recording, export the read-only JSONL from the
Chat container, and inspect actual movie frames plus presentation geometry and
native editor/draft/selection. An automated straight drag is insufficient.
The archived harness is a post-run snapshot; unrelated later methods are not
represented as executed in this acceptance.

## Evidence categories

The earlier actual-app opening, commit-initiated dismissal, full interactive hide,
reopening and incoming/pagination reader checks remain recorded in
[ACKNOWLEDGED_FOCUS_VALIDATION.md](ACKNOWLEDGED_FOCUS_VALIDATION.md).
The direct UIKit probe establishes platform behavior only. Neither its passes nor
state tests substitute for the new owner-performed application gestures.

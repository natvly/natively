# Keyboard motion and message-reader position

7 November 2026. **Historical diagnosis; superseded by the approved implementation.**
[Fresh matched before/after and owner-held reversal validation](VIEWPORT_ANCHORING_VALIDATION.md)
records the removed 313-point shift and current limits. The observations below
retain their original before-correction scope and checksums. This extends,
rather than replaces, the original Chat goal and the earlier composer/focus work.
The latest owner recording is
`/Users/binemmanuel/Downloads/ScreenRecording_11-07-2026 21-25-36_1.MP4`.
Its full 46.823-second sequence and late-motion detail were inspected before code
changes, using decoded frame sheets. Natively has shorter content than the
reference in that recording; that difference cannot establish an offset defect.

## Fresh findings, separated by owner

The current normal Chat app was rebuilt and installed on the approved existing
iOS 27 simulator. A disposable read-only observer samples native geometry, physical
scroll offsets, tracking/dragging/deceleration, presentation layers, individual
message frames, editor identity, focus, draft and selection. It changes no scroll
or editing behavior. No production source has changed for this investigation yet.

### Short-content bounce is reproduced by UIKit

Chat's initial content height is 643.67 points. With the multiline draft and shown
keyboard its viewport is 556, starting physical offset 87.67. A slow downward drag
first scrolls to zero and then bounces to approximately -36.33. At the first
keyboard-driven viewport expansion, the physical offset returns to zero while the
finger is still tracking. The message content therefore initially moves downward
and then resets upward, after which it cannot scroll farther toward older content.

An independent public UIScrollView with the same content height, shown/hidden
viewports, initial position and native interactive keyboard dismissal reproduces
this reset. The native comparison recordings and traces were inspected. This
specific behavior is not evidence of stale Dart replay. No extra wallpaper padding,
forced scrolling or custom bounce is proposed to conceal it. The reference's
longer content makes this short-content comparison visibly different.

### An independent idle history-reader jump is demonstrated

Loading one older-history page makes actual Chat content height 1062. A full
interactive dismissal leaves physical offset 57 with viewport 869. The same
“Have you seen the new garden beds?” label is at y525.33. Tapping the retained
editor to reopen changes viewport to 556 and physical offset to 370; the label
moves to y212.33. That is an unintended 313-point reader displacement with no
content change or active scroll gesture. Draft and native editor remain retained.

The owning path is:

1. Native keyboard guide -> existing environment publication -> approved idle
   frame handoff -> Dart Scaffold/Column constraints -> retained list frame.
2. NativelyIosHost batches the frame update on the existing NativelyScrollView.
3. endHostBatchUpdate/applyCurrentLogicalOffset preserves logical136, recalculating
   physical = content1062 - viewport556 - logical136 = 370.
4. Message content consequently moves up by the viewport's 313-point shrink.

The lazy list does not issue a keyboard scroll-to-bottom command. Its content
height and keys remain unchanged here. Plain UIKit retains physical position on
reopening instead. A pinned Flutter oracle independently confirms that the current
reverse logical-pixel policy also shifts a fixed row by -313. ADR-0017 explicitly
requires that policy, so changing it needs a bounded compatibility amendment.
[Exact proposed correction and decision](../native_scroll_viewport_anchoring_2026-11-07/README.md).
No new public property, keyboard timing, transport or animation is proposed.

## Fresh evidence and its limits

[Provenance and source snapshots](evidence/remaining/keyboard-reader-motion/PROVENANCE.json)
record the exact normal build, external UI driver, read-only observer, source
recording digest, app recordings, traces and inspected sheets. Framework-only
UIKit and Flutter evidence is linked from the proposal, not represented as Chat
application acceptance.

- Relevant existing Dart baseline: 49 tests pass (list, Chat rows and identity).
  No new correction or failing-before/passing-after regression is claimed yet.
- Actual long-content automated app sequence passes its endpoint/draft assertions.
  Its trace nevertheless demonstrates the reader jump above; a driver pass does
  not establish correct motion.
- The short-content driver's partial drag/release cancellation assertion fails:
  native release fully dismisses. This is not a held reversal and is not counted
  as cancellation evidence.
- Both matched short/long UIKit comparison drivers pass their recorded actions.
  Their native traces establish behavior, not framework acceptance.
- The approved simulator is prepared and recording for an owner-performed held
  reversal at an older reading position. Result pending; do not mark cancellation
  accepted until the actual recording and message frames are inspected.
- Android has not been freshly checked for a correction, because no shared/native
  production correction is implemented. Earlier Android reader/focus evidence is
  reused only for its original incoming/prepend/keyboard endpoint scope.

Earlier held-gesture evidence remains valid for retained editor/draft/selection
and composer/viewport edge gaps. It did not establish message-content anchoring
through every resize; the latest recording reopens that part of acceptance.
The original 58-point end-following explanation and separate corrected +49-point
keyed-reconciliation defect remain as recorded in READER_POSITION.md.

## Outstanding integrated acceptance

After the resize decision and implementation: short/long newest/history motion,
opening, held drag/reversal, full hide/reopen and repeated sequences; multiline
retention; incoming/sending/prepending while reading; light/dark and narrow/larger
text; Android density/native gesture behavior if its scroll mapping changes.
Preserve the current composer and native editor, approved handoff/focus boundary,
lazy construction, keys and native identities. N1 remains pending and unimplemented.

The preceding outstanding matrix records the investigation stage. The subsequent
approved viewport amendment and actual held-reversal acceptance are recorded in
[VIEWPORT_ANCHORING_VALIDATION.md](VIEWPORT_ANCHORING_VALIDATION.md). Independent
Back indicator text was then separately approved and implemented; final actual Chat
preserves Local chat lab in history with count 3 and native-size arrow. See
[BACK_INDICATOR_VALIDATION.md](BACK_INDICATOR_VALIDATION.md) and the current
[remaining checklist](REMAINING_WORK.md). Earlier source observations are historical;
they are not current acceptance claims. Current owner call edits remain preserved.

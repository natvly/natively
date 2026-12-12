# Native scroll viewport anchoring

7 November 2026. **Bounded amendment approved and implemented in the existing native scroll owners.**
The original Chat goal remains active. This responsibility is separate from
keyboard geometry delivery: the composer and viewport frames already receive the
approved native transaction. [Chat integration](../chat_example_2026-11-07/KEYBOARD_READER_MOTION.md)
records the historical discrepancy. [Implementation and regression results](IMPLEMENTATION.md)
and [fresh actual application validation](../chat_example_2026-11-07/VIEWPORT_ANCHORING_VALIDATION.md)
record the matched removal of the 313-point shift and inspected owner-held history reversal.
Broader iOS failures and unavailable checks remain explicit; the full Chat goal is open.

8 November continuation: the owner's exact oldest/top-boundary overscroll during
keyboard dismissal is reproduced and traced to the native frame setter's
incidental clamp. Short and long plain UIKit comparisons both reproduce it;
native behavior alone does not close the requirement. A synchronous live-native-
position probe avoids the reset while preserving native bounce after release.
The [bounded active-resize decision](ACTIVE_OVERSCROLL_DECISION.md) is separate
from the idle-reader amendment and is now approved and implemented. Nine focused
native tests pass, and rebuilt actual Chat short/long dismissal/reopening checks
pass. The owner's exact oldest/top-boundary held reversal is now inspected and
passes with retained editor/draft/selection/focus and native settling after release.
Fresh separate history/newest opening/reopening checks pass; the nine-test native
matrix also covers viewport-sized content. [Current actual acceptance](../chat_example_2026-11-07/OLDEST_BOUNDARY_SNAP.md)
keeps these scopes and the remaining original-goal prerequisites explicit.

## Demonstrated discrepancy

The former vertical reverse mapping preserved logical distance from the content
end during an idle viewport resize. In the actual application, a 1062-point
conversation has viewport 869, physical offset 57 and logical offset 136. Reopening
the keyboard changes viewport height to 556. Before correction, Natively changed physical offset to
370, moving the same message from y525.33 to y212.33: exactly 313 points upward.
There is no active drag, content edit or explicit scroll command at that point.
The editor, draft and native identity are retained.

A matched plain UIScrollView with content height 1062 and viewports 869/556 retains
its physical reading position when reopening. Its independently observed run
retains physical 193 through the first reopening, and physical 0 through the
second. These are equal geometry comparisons of the resize rule, not claims that
the different finger sequences ended at identical offsets.

Separately, short content (643.67; shown viewport 556; initial physical 87.67)
produces a top bounce near -36.33 while dragging. On the first viewport expansion,
both Natively and plain UIKit reset it to approximately zero while tracking. That
specific downward/upward reset is native UIScrollView resize/bounce behavior.
This idle amendment does not replace it with custom physics or conceal it with
padding. The subsequent exact owner reproduction and bounded active-resize
correction are tracked above; this observation is not acceptance of that snap.

## Exact approved contract amendment

**Public Dart API change: none.** Amend ADR-0017 section 4's idle viewport-resize
rule and the corresponding Native Hosts rule as follows:

- For a vertical reverse scroll host, an idle **viewport-only** resize preserves
  the current physical reader position if its pre-resize logical offset is greater
  than zero. Clamp only where the new physical range requires it.
- At logical zero, retain end-following: the physical offset becomes the new
  physical end. A short conversation with no scroll range follows this same rule;
  its existing top-start structural layout remains unchanged.
- During native tracking, dragging, deceleration or status-bar scroll-to-top,
  continue adopting the platform's live physical position. Never write a retained
  pre-gesture offset over the interaction.
- Content extent changes, keyed row corrections, explicit commands, reverse/axis/
  text-direction changes, keyboard reveal-range changes and adjusted-inset changes
  retain their existing contracts. A batch containing any such change is not a
  viewport-only resize. Width changes that reflow messages are content/layout
  changes and continue through the existing keyed extent owner.
- Horizontal and ordinary forward mapping are unchanged. RTL does not reverse a
  vertical list's physical axis, so the vertical rule applies in both directions.

This intentionally changes the previously documented all-idle-resizes-preserve-
logical policy. It is not claimed to match Flutter's reverse-list resize policy.
The pinned Flutter oracle retains pixels 136 and moves a fixed row by -313 when
869 becomes 556. The approved exception satisfies the Chat reader requirement
through reusable native scroll ownership, without a chat property or keyboard-
height heuristic. If keeping Flutter's old default is mandatory, an explicit
opt-in policy would require a separate public API decision; none is proposed or
implemented here.

## Owning code and internal representation

Existing abstractions inspected:
- ScrollController, ScrollView/ListView and Chat's retained MessageList.
- LazyViewport's measured extents, stable keys and relative offset corrections.
- iOS NativelyScrollView.beginHostBatchUpdate/endHostBatchUpdate,
  layoutSubviews and applyCurrentLogicalOffset.
- Android NativelyScrollView's same batch, layout and logical mapping owner.
- Existing ScrollMutation/native Scroll event; no new transport is needed.

Reason a new abstraction is necessary: none. Extend the existing native geometry
batch's initial snapshot with the prior physical position, viewport and mapping
inputs needed to distinguish a viewport-only resize. This is an ephemeral batch
snapshot, not a queue, lifecycle, replay rule or new synchronization service.
Standalone native layout uses the same previous-geometry snapshot. After the
geometry is committed, adopt the resulting live logical offset and deliver it
through the existing scroll-observation path so Dart's lazy range/controller do
not retain old coordinates. Explicit corrections/commands take precedence as today.
Do not add an end-of-gesture scroll command or change N1's preparation contract.

Ownership analysis:
- Dart owns content, stable row identity, structural constraints and explicit
  programmatic scroll intent.
- Natively owns logical/physical coordinate conversion and native frame batches.
- UIKit/Android own gestures, physical scrolling, bounce/fling and keyboard motion.

Platform requirement being satisfied: an unchanged content coordinate remains at
its visible reading position during viewport-only resizing away from the followed
end. Why existing ownership is insufficient: the current idle mapping actively
moves that coordinate by the viewport delta even though native scrolling has not
requested that movement. Correct this existing mapping owner rather than adding
Dart scroll compensation.

## Acceptance before completion

Native regressions must first fail on the existing mapping, then pass for:
viewport shrink/expand at a history offset; zero/end following; constrained physical
clamping; repeated resize/reversal; both vertical text directions; content/axis/
direction changes preserving prior behavior; live native interaction causing no
stale offset write; retained controller/lazy range observations. Verify the same
rule on Android, including density rounding and a running native fling.

Actual Chat recordings must inspect short and long content, newest and historical
positions, multiline drafts, keyboard opening/full dismissal/reopening and an
owner-performed held downward drag reversed before release. Compare message
presentation positions, physical offsets and composer/viewport edges; a passing
endpoint or unit test is insufficient. Preserve stable editor selection/focus,
message keys, native identity, send/incoming/prepend policies and existing styling.

## Minimal existing-owner reproduction

This uses the current native scroll host directly; it has no keyboard or Dart
compensation. Run inside the existing UIKit host test target on an approved
simulator, not as a substitute for actual keyboard acceptance:

```swift
let scroll = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
scroll.isReverse = true
scroll.updateContentSize(width: 440, height: 1062)
scroll.jumpTo(logicalOffset: 136, animated: false)
// Physical y is 57; this is a history reader, not the followed end.

scroll.beginHostBatchUpdate()
scroll.frame.size.height = 556
scroll.endHostBatchUpdate(applyOffset: true)
// Before correction: physical y370. Approved implementation: physical y57.
```

## Evidence and reproduction

[evidence/PROVENANCE.json](evidence/PROVENANCE.json) records originals, SHA-256,
source snapshots and evidence scope. No historical checksums were replaced.
NativeComparison.swift is a disposable UIKit probe, not production architecture.
The observer and actual application evidence remain with Chat integration.

Use only approved existing simulator 394B2939-328F-412D-9199-74C45E9164E6.
Copy NativeComparison.swift into the existing disposable keyboard probe project,
compile for arm64 iOS Simulator, sign ad hoc and install on that simulator. The
archived ControlTests.swift in Chat integration contains testReaderNativeShort
and testReaderNativeLong. Pass --long for 1062-point history; default is 643.67.
Each fresh launch writes Documents/geometry.jsonl; save it before the next launch.
The one-time keyboard-did-show offset establishes the starting position only;
subsequent reopening does not reset it. Display-link sampling is evidence only.
Disable test parallelization and automatic device cloning as in the Chat driver.

For the pinned Flutter comparison, copy viewport_resize_oracle.dart.txt into the
existing /tmp/chat-reverse-oracle/test/ project and run its test with
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter. Source inspection
confirms applyViewportDimension and ScrollPhysics.adjustPositionForNewDimensions;
the executed oracle independently records pixels136 and row473.999→161.

Flutter API verified: no new constructor or property is proposed. Existing
reverse/controller APIs remain. Flutter baseline: 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e` (verified locally).
Intentional deviation approved by the owner: physical reader preservation on
idle vertical reverse viewport-only resize away from the end.

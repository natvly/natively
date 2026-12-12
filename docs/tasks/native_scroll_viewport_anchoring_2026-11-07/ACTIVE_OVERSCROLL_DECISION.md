# Active native overscroll during viewport resizing

8 November 2026. **Owner-approved bounded implementation and exact-boundary actual acceptance completed.**
The idle-reader amendment remains protected. Short/long actual dismissal/reopening
and the owner's oldest/top-boundary held reversal are inspected. This closes the
scoped snap correction, not the original complete Chat design goal.

## Demonstrated cause

The owner performed the exact requested gesture in actual Chat: keyboard open,
oldest/top boundary, physical offset zero, Yesterday and “Have you seen the new
garden beds?” below the header, finger dragging downward beyond that boundary.
The inspected recording contains two partial drags/reversals and a final full
hide. The live offset-writer trace identifies UIKit's scroll-view frame setter,
not a Dart scroll command, as the reset writer. At the first resize while tracking
and dragging, physical y changes **−48.67→0** as viewport height becomes 561.
The unchanged conversation extent is 643.67. The keyboard/composer continue moving.
All seven rows are materialized; no lazy prepared-range correction, jumpTo or
programmatic scroll command occurs during these gestures.

The path is native guide layout → current environment publication → approved
idle-only frame handoff → Dart viewport layout → native host frame assignment →
UIScrollView.setFrame → UIKit's incidental content-offset adjustment. The approved
post-acknowledgement focus and composer handoff are not the fault and remain intact.

A plain UIScrollView reproduces the reset with content heights 643.67 **and 1062**.
It also resets when only bottom contentInset changes. Assigning bounds and center
instead of frame does not avoid it. Thus neither content length nor a frame-setter
spelling change establishes a correction. This is observed native resize behavior,
not evidence that the application must accept the snap.

## Smallest proposed correction and exact ADR clarification

Public Dart API, ABI, transport, keyboard geometry and structural layout: **no
change**. Extend the existing iOS NativelyScrollView frame/bounds sizing owner;
do not introduce another scroll owner or synchronization service.

Amend ADR-0017's active native-position rule and NATIVE_HOSTS as follows:

> During an active finger drag at the physical top elastic boundary, a height-only
> native viewport allocation must not replace the gesture's immediately current
> physical offset with the incidental clamp caused by that allocation. The native
> sizing owner reads that position immediately before the synchronous size change,
> applies the size, and restores it in the same call only if UIKit changed it.
> It then adopts the resulting live logical position through the existing owner.
> No value survives the call. Release, bounce, reversal, momentum and ordinary
> scrolling remain platform-owned. No batch-start or Dart offset is replayed.

Eligibility is deliberately bounded: vertical reverse host; actual native
tracking **and** dragging; negative physical overscroll beyond adjusted top;
unchanged width, content extent, adjusted insets, axis, direction and keyboard
reveal range; only viewport height changes. Explicit commands and keyed content
corrections retain precedence. No idle, deceleration-only, status-bar scroll-to-top,
horizontal, forward or mapping-change policy is added. Standalone frame/bounds and
batched allocation must share this same sizing owner without double restoration.
The existing applyHostMapping suppression prevents an incidental intermediate
clamp from being published as user intent; the existing observation path publishes
the settled live value. The approved idle-history/end-following rule is unchanged.

Internal representation: one synchronous local physical CGPoint plus the existing
geometry inputs. No retained request, queue, epoch, timer, retry, polling, new
animation or lifecycle state is required. Assign contentOffset directly; do not
use setContentOffset(animated:), which can terminate native inertia (ADR-0018).

Existing abstractions inspected:
- NativelyScrollView.frame/bounds, captureViewportResize, GeometrySnapshot,
  applyHostMapping, applyCurrentLogicalOffset and host batch entry/exit.
- retireKeyboardRangePreservingPhysicalOffset, the existing same-call native
  physical-position pattern for an incidental content-extent clamp.
- LazyViewport keyed extent correction, prepared range and ScrollController.
- UIKit frame/bounds/contentInset setters, keyboardLayoutGuide and interactive
  keyboardDismissMode; independent short/long native comparisons.

Reason a new abstraction is necessary: none. Correct the existing native sizing
owner. The disposable LiveResizeScrollView is a hypothesis probe, not a proposed
production class or reusable architecture.

Ownership analysis:
- Dart owns content, stable identity, structural viewport dimensions and explicit
  scroll intent.
- Natively owns applying those dimensions without accidentally replacing current
  native gesture coordinates, and logical/physical conversion.
- UIKit owns the finger trajectory, elastic offset, keyboard motion, release,
  bounce and deceleration. Android keeps its existing native implementation.

Platform requirement being satisfied: preserve the current native finger-owned
coordinate through a Natively-initiated allocation change. Why existing ownership
is insufficient: the allocation's incidental UIKit clamp is currently accepted as
if the finger requested it. The existing active rule only adopts the already
clamped result; the earlier amendment changed idle anchoring only. The owner has approved this exact active
resize clarification; the accepted ADR and Native Hosts contract are amended before production code.

## Bounded native probe result

The same public UIScrollView and manual native frame allocation were tested with
and without the synchronous preservation. A real injected finger drag starts at
the oldest/top boundary with keyboard visible. Display-link sampling is read-only;
only native layout/guide callbacks change the viewport. No keyboard timing or
synthetic keyboard motion is introduced.

| Content / mode | First observed active resize | After release |
| --- | --- | --- |
| 643.67 / baseline | height 556→562.33, physical −153.33→0 | native settled y0 |
| 643.67 / live position | height 556→562.33, physical −153.33→−153.33 | native settled y0 |
| 1062 / baseline | height 556→562.33, physical −153.33→0 | native settled y0 |
| 1062 / live position | height 556→567.33, physical −155→−155 | native settled y0 |

The longer run's first observed guide resize skips one smaller allocation; it is
not represented as an identical frame sample. All four drivers complete, but
passing drivers alone do not establish the correction. Inspected recordings show
the baseline row snapping upward during keyboard descent, and the live variant
continuing downward before UIKit bounces back on release. The 72.548-second native
movie and traces are **independent probe evidence, not corrected Natively Chat**.
The native comparison has no Chat header, uses six/ten fixed native rows and a
one-point different viewport baseline (556/869 versus Chat 557/870).

## Implementation and focused regressions

The existing NativelyScrollView frame/bounds setters now share resizeViewport.
It captures the immediately current geometry, applies the native size setter
inside the existing applyHostMapping suppression and restores only an eligible
live physical position changed by that setter. Nested allocation cannot restore
twice. The current logical position is then derived from the live result.
hasUnchangedScrollMapping reuses the mapping checks shared with idle resizing.
No Dart, Android, ABI, transport, focus or composer source changes are required.

Tests were added first. The three new tests produced 97 failing assertions across
two tests on the old implementation; the exclusion test already passed. The same
three tests plus six existing reader/mapping/interaction tests now pass: nine
tests, zero failures, 0.067 seconds of test execution on the approved iOS 27
simulator. This covers stale batch snapshot versus current finger position,
frame/bounds, batched/standalone allocation, short/long content, vertical LTR/RTL,
intermediate clamp suppression and incompatible mapping/content/command exclusions.
The existing newest/history and active-position tests remain green.

Actual Chat was rebuilt successfully. The short-conversation driver passes
repeated oldest/top-boundary full dismissal/reopening and closed-keyboard bounce
in 36.972 seconds. Native sampling retains one editor and the draft; resize writer
pairs restore the current position synchronously (first observed −160→0→−160).
The inspected recording shows downward motion followed by UIKit bounce after
release. Loaded-history dark-theme Chat also passes repeated dismissal/reopening
and closed-keyboard overscroll in 61.174 seconds, with a multiline draft and one
retained native editor. Its first observed resize is −159.67→0→−159.67. Both full
application recordings were inspected; neither is a held-cancellation test.
[Application after evidence](../chat_example_2026-11-07/evidence/oldest-boundary-after/PROVENANCE.json)
retains the recordings, lossless traces and external driver snapshot separately
from the independent native probe. The subsequent owner-held reversal is recorded
separately below; the earlier full-dismissal ledger is not rewritten.

## Remaining integrated acceptance

The owner's held oldest/top-boundary reversal is now complete and inspected in
actual Chat. Three down/up sequences occur inside one native tracking interval;
the keyboard ends open, with one editor, unchanged draft/selection/focus. All 164
observed resize clamps are immediately paired with restoration in the same native
setter call. After release UIKit settles the bounce. [Actual motion and provenance](../chat_example_2026-11-07/OLDEST_BOUNDARY_SNAP.md)
separate this acceptance from the independent native probe.

Fresh history/newest integration drivers also pass (34.726/28.354 seconds). History
anchor remains y=164 across opening/reopening; newest text-to-editor gap remains19
through opening and multiline growth. Recordings and dense frames were inspected.
No fresh newest-end held-cancellation or long-content held-reversal result is
inferred from these full-dismissal checks; earlier unchanged-path evidence remains
scoped explicitly. The matrix now includes viewport-sized 557, short 643.67 and
long 1062 content. All nine tests pass again in 0.078 seconds. [Framework source/log ledger](evidence/active-resize-equal-viewport/PROVENANCE.json)
retains this additional test execution without changing the original red/green ledger.

Fresh Android native hide/reopen, retained typing, themes, menu, sending and
immediate subsequent typing have been exercised and inspected. The active patch
changes no shared Dart or Android source. The combined focused Dart run passes
118 tests; it protects lazy rows, identity, draft transitions and existing menu
admission but is not proof of scrolling motion. Preserve composer style,
accessory, focus and all approved keyboard contracts. Do not claim held
cancellation from a full-dismissal driver.

Flutter API verified: no API changes. Baseline remains pinned Flutter 3.47.2.
Intentional deviation: the earlier approved idle reverse anchoring deviation
remains; this approved native sizing clarification additionally preserves current
elastic position through active allocation rather than accepting UIKit's default
resize clamp. No Flutter active-overscroll equivalence is claimed.

## Evidence

[Framework probe ledger](evidence/active-overscroll/PROVENANCE.json) records source,
logs, compressed traces, inspected derived frames and native movie provenance.
[Actual Chat reproduction](../chat_example_2026-11-07/OLDEST_BOUNDARY_SNAP.md)
keeps the owner's recording and application trace separate. Historical hashes and
previous acceptance scopes are not rewritten.

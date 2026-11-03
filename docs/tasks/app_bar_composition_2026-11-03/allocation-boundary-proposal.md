# ADR-0045 allocation-boundary clarification — accepted

Status: owner confirmed on 3 November 2026 in this task:
“Accept documented transient refit clipping. Preserve ADR-0045’s existing sizing
contract. Temporary clipping during an allocation change is acceptable; persistent
clipping after layout settles is not.” The owner also required retained identity
and interaction, stable refitting without repeated oscillation, frame evidence,
and no new sizing/synchronization mechanism. No protocol/architecture change
implemented.
This is limited to transient native content refitting; it does not reopen hosting,
button feedback, Android leading placement or the committed avatar mapping.

## Conflict demonstrated

ADR-0045 sizing step 5 explicitly clips to a new native rectangle between its
allocation notification and the following ordinary Dart flush. The new task asks
that painted badge content remain inside the allocation without clipping. Those
requirements differ during a resize, even when the native offer is sufficient.

A real Android API36 pre-draw probe records an image at `(0,12)-(72,84)` and pill
at `(84,21)-(174,75)` inside a root resized to `174×72` physical pixels when
returning from 2× text. These are the preceding 108-high allocation's centered
positions. The next Dart pass corrects them. Settled captures, widths and input
pass. The initial strict frame assertion failed and is retained as provenance; the
accepted assertion now requires settled containment while recording intermediate
frames, rather than rejecting the explicitly permitted transition.

This is not insufficient toolbar space, a badge outside its requested box, a
second inset subtraction or preferred-size oscillation. Native fitting and Dart
internal layout finish on different ordinary passes. A fixture offset, font
shrink, fixed count width or ignoring the pre-draw assertion would conceal it.

## Accepted boundary

- Native placement/allocation takes effect immediately.
- During the existing allocation-event → ordinary-flush interval, native clipping
  can transiently conceal descendant pixels from the preceding tight layout.
- After settling, all requested content that fits the native offer must fit its
  allocation; no persistent badge truncation or font reduction is admitted.
- Stable State, native identity, current callbacks and accessibility remain
  mandatory during refitting.
- Documentation discloses the transient interval and frame-level evidence;
  screenshots or settled bounds alone do not establish absence of transient clipping.

This confirms ADR-0045 step 5 for the new client and narrowly resolves the stricter
wording in the initial task. It adds no API, ABI or native-layout ownership. The
pre-draw/display-link probes retain transition observations; settled-containment,
identity and input assertions remain mandatory. No synchronous native→Dart layout,
delayed native fitting, snapshot presentation, acknowledgements or scheduling is
introduced. The initially strict failing test excerpt is retained as provenance.

## Validation requirement

Keep the runnable ordinary-widget compositions, invalidation/readiness corrections,
Dart/Flutter regressions and native real-input evidence reviewable. Acceptance
requires final probes showing stable refitting and no persistent overflow. Full VoiceOver, iOS16–25,
Live Dev and unchanged bootstrap baseline gaps remain separately recorded.

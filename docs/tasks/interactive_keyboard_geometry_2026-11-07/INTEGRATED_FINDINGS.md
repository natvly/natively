# Integrated keyboard geometry — 7 November 2026

Current status: the approved handoff and synchronous acknowledged-focus correction
are implemented. [Fresh actual application evidence](../chat_example_2026-11-07/ACKNOWLEDGED_FOCUS_VALIDATION.md)
passes opening, commit dismissal, full interactive hide and reopening. Subsequent
[viewport integration and owner-held reversal acceptance](../chat_example_2026-11-07/VIEWPORT_ANCHORING_VALIDATION.md)
records inspected newest/history cancellation evidence within its stated scope.
[Native integration fixtures](INTEGRATION_FIXTURE_VALIDATION.md) now exercise the
approved geometry owner. The following traces describe the historical failures
that led to the correction and retain their original provenance.

Historical status: **not accepted**. This is actual Natively Chat evidence, distinct from the
independent UIKit guide probe. Neither a successful build nor the earlier native
probe establishes integrated keyboard motion.

## Observed boundary

The source-line excerpt and full compressed trace are in
[evidence/integrated-motion](evidence/integrated-motion/). Their
[provenance](evidence/integrated-motion/PROVENANCE.txt) records the snapshot hash.
The sampler is read-only, disposable evidence; it is not a production candidate.
The actual screen recording and failed cancellation-test log remain
[Chat integration evidence](../chat_example_2026-11-07/evidence/remaining/implementation/).

| Trace time, seconds | Observation | Composer editor |
| --- | --- | --- |
| 4.93 | Hidden guide top 922 | top 872, focused |
| 5.161 | Guide/model top 609; presentation top 922 | model top 559, presentation top 872 |
| 5.206 | Presentation top 912.62 | presentation already 559 |
| 5.240 | Presentation top 831.8 | presentation still 559 |
| 5.589 | Presentation reaches 609 | endpoint remains 559 |

All coordinates are logical points in the same window. The editor instance remains
`0x102be0e00`; this is a geometry mismatch, not editor replacement. During the
interactive portion, guide model and presentation track together, while the editor
can trail by one delivered update. At release, the guide's model again becomes the
endpoint before its presentation arrives there.

The attempted partial dismissal completed dismissal; XCTest's keyboard-still-shown
assertion failed. Consequently **cancellation, subsequent reopening and completion
of that test are unverified**, not passes. They remain mandatory acceptance checks.
The trace's sampled guide presentation is an observational comparator; the recording
is the actual application visual evidence.

## Source-mapped cause

1. `NativelyKeyboardObservation.layoutSubviews` in
   `native/ios/Sources/NativelyIos/NativelyEnvironmentEvents.swift` reads converted
   view bounds. These are UIKit model geometry. During an animated layout pass,
   model geometry can already be the final target. The observer's presentation
   layer in the trace demonstrates this distinction directly.
2. `NativelyIosHost.ensureEnvironmentObservers` publishes that model rectangle
   through the existing environment and route owners. Dart stages media/layout
   work. Merely renaming this value “actual” cannot make it presentation geometry.
3. `RuntimeSession` normally schedules the work. The later canonical commit occurs
   after UIKit's inherited animation context has unwound. The composer therefore
   paints its final frame immediately while the keyboard is still moving.
4. The existing host frame application already permits retained frames to inherit
   a current UIKit animation context, excluding initial/recycled applications.
   The existing `__natively_runtime_frame__` / `flushPendingNow` path can consume
   pending work only when the engine is idle. Route appearance/layout already uses
   this path. The keyboard observer currently does not invoke it.

This disproves the proposed K wording that every guide layout callback carries
current painted occlusion. Interactive model updates and animated endpoint updates
must be distinguished without a presentation sampler in production.

## Concrete additional scheduling decision

The approved K contract explicitly required stopping at an integrated lag boundary
before changing ordinary deferred service. The owner approved this bounded
replacement on 7 November 2026, rather than silently reviving the historical notification animator:

- After the guide observation has published root and route environments and those
  callbacks have returned, offer **one existing idle-only runtime-frame handoff**
  within that same native layout callback. Do not flush inside the environment
  callback or while the engine is non-idle.
- Use the existing native inherited animation transaction for compatible retained
  frame changes. Add no animator, saved duration/curve, presentation polling,
  guessed timing, retry, post-commit queue or stale-state replay.
- Keep the existing normal pending path if work cannot be consumed. That fallback
  is safety behavior, **not** motion acceptance. Explicitly test dismissal initiated
  inside a native commit, where the previous ADR candidate was insufficient.
- Confirm eligibility of retained frames versus new/rebound views and coalesced
  nongeometry updates. If the current frame application cannot preserve that
  boundary, return the exact additional decision before expanding it.

Public API, NATE bytes and mutation ABI are unchanged. This changes the approved
scheduling/animation-context boundary. The owner's explicit approval is recorded below.
It is a concrete candidate, not a claim that nested dismissal is solved. The first
integrated run must establish show, drag, cancel/reversal, dismissal, reopening,
editor identity and viewport edges at both newest end and older history. A remaining
non-idle failure must stay visible and be reported; no completion claim is allowed.

Existing abstractions inspected:
- Native guide observer, environment snapshot/dedup and route environment refresh.
- Existing runtime-frame event, RuntimeSession idle guard and canonical engine flush.
- Existing retained frame application and initial/recycle animation suppression.

Reason a new abstraction is necessary:
- None proposed. Reuse the current owners and one existing handoff.

Ownership analysis:
- Dart owns structural endpoint layout and retained application state.
- Natively owns environment adaptation and safe canonical scheduling.
- UIKit owns keyboard presentation, interruption, focus and interaction.

Platform requirement being satisfied: native retained geometry must participate in
its current native transaction rather than applying the model endpoint later.
Why existing ownership is insufficient: the default asynchronous handoff loses
that transaction; observing model bounds alone does not provide painted motion.

## Approved handoff and fresh native regression

The owner approved the bounded existing-frame handoff after all environment callbacks
return, preserving the idle guard, with no timing guesses, polling, retries or replay.
They explicitly required actual application checks including cancellation/reversal,
reopening, dismissal initiated during a native commit, newest and older reader
positions, editor identity, selection and draft retention. Deferred fallback remains
safety only; jumps or trailing are not accepted.

`KeyboardGeometryHandoffTests.testOfferFollowsEnvironmentReturnWithinNativeTransaction`
passed on the existing approved iOS 27 simulator. It verifies environment callback
return precedes the frame offer, inherited native animation context is still active,
and unchanged geometry does not offer another frame. This controlled native test
does not exercise a real keyboard or establish application motion acceptance.

## Fresh actual-application acceptance — native commit boundary

The idle handoff improves opening and ordinary interactive hiding; it does **not**
complete K. Two fresh actual Natively application runs now demonstrate the outstanding
non-idle failure, at the newest position and after loading/reading older history.
Both drivers pass their endpoint assertions; both fail motion acceptance.

A disposable entry point retains the normal Chat application and existing editor,
controller and FocusNode. A real software-keyboard tap inserts `q`; a controller
listener issues one existing unfocus request. No timing, keyboard replay, forced
frames or normal-UI debug controls are involved. The read-only native observer records
resignFirstResponder inside NativelyIosHost.applyProperty / applyDecodedMutations.
This is an actual Natively app with acceptance instrumentation, not an independent
UIKit probe or the ordinary production entry point. Sources, driver logs, traces
and the older-run recording are under [commit evidence](evidence/commit-dismiss/PROVENANCE.json).

| Run / logical time | Guide presentation top | Editor presentation top / bottom | Viewport bottom |
| --- | --- | --- | --- |
| Newest, 9.5448 | 609 | 558 / 607 | 556 |
| Newest, 9.7282 | 695.296 | 871 / 920 | 869 |
| Newest, 9.8115 | 859.405 | 871 / 920 | 869 |
| Older, 19.9888 | 609 | 558 / 607 | 556 |
| Older, 20.1554 | 748.651 | 871 / 920 | 869 |
| Older, 20.2388 | 878.643 | 871 / 920 | 869 |

The guide is still visibly moving when composer/viewport reach their hidden-keyboard
endpoints. Same editor identities and draft/selection survive the dismissal. The
newest endpoint driver passes in 20.248 seconds; older passes in 30.981 seconds.
Neither pass establishes continuous motion or reader-anchor invariance across a
changing viewport. In the older run native offset changes 506→193 as viewport grows
313 points; do not conflate that native reverse-viewport response with the separate
incoming-message reader regression, which has its own before/after acceptance.

Source ownership is unchanged: focus is applied inside the native mutation commit;
the guide callback publishes environment, then offers the existing frame handoff;
RuntimeSession refuses because the engine is committingNative. The deferred geometry
commit arrives outside UIKit's current animation context. The current guard is
correct and must remain. ADR-0036 already records this exact boundary and forbids
recursion, saved timing, a post-commit queue or deferring focus solely for animation.
No such workaround is implemented. The required next decision is recorded in
[NON_IDLE_FOCUS_DECISION.md](NON_IDLE_FOCUS_DECISION.md).

## Partial release is not cancellation evidence

A five-point partial-release gesture in actual Chat completed dismissal. A matched
independent UIKit UIScrollView with keyboardDismissMode.interactive and UITextView
also completed dismissal with that input (14.350-second driver execution pass).
The first native attempt lacked a settled onscreen precondition; the second began
with the keyboard already hidden. Neither is acceptance evidence. Their preserved
logs make those exclusions reproducible; see
[partial-release provenance](evidence/partial-release/PROVENANCE.json).

These comparisons prevent attributing this particular release result to Natively,
but do not establish reversal/cancellation. The available public XCTest coordinate
operation supplies one straight held drag and release; it does not provide the
continuous held down-and-back trajectory needed here. No private event injection,
synthetic keyboard state or replay is used. Actual continuous cancellation/reversal
remains unavailable with the current input driver and requires a real supported
held multi-segment gesture or an owner-performed check. Opening, full interactive
hide and reopening traces are reused only for those motions.

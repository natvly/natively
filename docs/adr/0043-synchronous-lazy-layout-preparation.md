# ADR-0043: Synchronous preparation of an admitted lazy viewport range

Status: **Accepted for status-bar scroll-to-top only; general synchronous preparation deferred**
Date: 2026-10-24
Scope: iOS lazy viewport range maintenance during status-bar scroll-to-top. General synchronous touch preparation is not approved.

## Context and evidence

[Investigation and logs](../tasks/stage_3_appbar_evidence/synchronous_lazy_layout_2026-10-24/README.md) show same-thread UIKit layout → Dart preparation → canonical mutation application can finish synchronously on iOS 26.4 and 27.0 without nested native application in the observed runs. They do not establish universal readiness, zero blank frames, or a sufficient 120 Hz budget. The broad disposable flush is not the proposed production design.

Current asynchronous readiness can lag UIKit's position. Replaying offsets to compensate conflicts with native ownership. However, the existing synchronous flush is not a readiness API: it can return true while ADR-0035 withholds publication, and range events may call arbitrary application listeners and flush unrelated work.

## Original proposed decision (historical)

Admit a narrowly classified **lazy-range preparation request during native layout**, only when the runtime is idle, the session is live, no unresolved build failure exists, and the work can remain within the existing viewport's admitted structural scope. Keep arbitrary event callbacks deferred. Keep native-commit event buffering, no nested engine drains, snapshot acknowledgement and ADR-0035's global failure barrier.

Use existing row construction, reconciliation, LayoutOwner, materialization and MutationBatch paths. There must be one semantic implementation shared by dev and FFI transports, not a native row renderer or a second development behavior. Deliver application ScrollController listeners through the ordinary deferred path; do not silently run arbitrary app callbacks inside the new entry.

A completed result must mean the required range was successfully published, not merely that a flush was attempted. Distinguish not-admitted/busy from failure. Never interpret a swallowed Dart exception, void callback return, or unresolved build error as readiness. Preserve callback lifetime and hot-restart teardown rules.

This may require a new internal request/result boundary. Its exact shape and any ABI change require a reviewed amendment before implementation; this ADR does not bless repurposing the void event callback or adding a second transport interpretation.

## Ownership

Dart retains widget/State and structural layout ownership. Natively owns transaction safety, identity and published readiness. UIKit retains physical position, gestures, animations and display scheduling. Synchronous content preparation must not write the offset or turn UIKit animation into Dart replay.

## Owner decision — 2026-10-24

The owner approved the direction, not production implementation:

1. When synchronous range preparation is not admitted because Dart is busy,
   committing, has an unresolved build failure, is tearing down, or the work
   escapes its scope, retain the existing asynchronous path and prepared-window
   protection unchanged. No new timer, queue, retry, prediction or replay.
2. For admitted requests, synchronous preparation supplies visible-content
   correctness during UIKit layout. Asynchronous preparation supplies cache-area
   prefetch only, analogous in purpose to UIKit prefetching; it is not proof of
   visible readiness. Existing protection applies when the synchronous path is
   not admitted. This does not revoke the existing ADR-0018 status-top exception.
3. Before implementation approval, specify the boundary below and run a disposable
   range-only release probe on the owner's iPhone, measuring total frame cost
   including UIKit and displayed unprepared rows against UITableView. Exercise
   fast flings, overlapping rapid flicks and status-top from 500,000 pt.

The owner separately approved automated USB use for this probe. Existing scrolling
fixes remain in place. The disposable probe is not an implementation admission.

## Narrow request/result boundary (approved for status-bar scope below)

### Request and admission

The native host requests readiness for one live lazy viewport at its **current**
physical position during its UIKit layout pass. Inputs identify that viewport by
its existing native node identity and supply the current logical offset and
viewport dimensions and the required content interval, in logical units under
the existing axis/inset/reversal mapping. The required interval covers the full
physical scroll-view bounds, including content visible through translucent native
chrome. An inset-adjusted ScrollController offset is not its leading edge. This is observation, not an offset command, prediction or destination.
No new session epoch or queued request is introduced.

The runtime adapter checks the existing session lifetime and engine state. The
engine admits only an idle, non-recursive request with no unresolved build error
or failed native commit. The widget adapter checks the active viewport, established
constraints, and that required work is confined to its existing subtree. Pending
unrelated builds, root/environment changes, navigation publication or layout
outside that scope cause non-admission; the request does not drain them.

The engine owns the transaction. It uses existing scoped descendant configuration,
row reconciliation, structural layout, native materialization, differ and canonical
MutationBatch consumption. It must validate the mutation scope **before** native
application, including removed rows that no longer appear in the desired tree.
Only viewport properties/geometry and its admitted row descendants may change;
no navigation, root-environment, unrelated event or presentation operations are
allowed. Structural layout remains independent of transport. This is not a call
to the general engine flush from inside layout.

### Result semantics

- **Complete:** every row intersecting the requested visible interval has completed
  Dart construction and layout under current constraints; all required native
  nodes and frames were applied successfully and acknowledged in the committed
  snapshot. No staged publication, pending detach, unresolved layout or retained
  build failure prevents those rows from being drawable before the outer UIKit
  layout returns. Cached off-screen rows need not be prepared. Existing cache retention must not
  be disabled as a side effect of a visible-only request. Rows still visible
  beneath translucent chrome must not be evicted. An empty batch is
  complete only if this readiness already holds, not merely because no work ran.
- **Not admitted:** an existing admission guard or scope check refused the request.
  Return a reason (busy/committing, failure barrier, lifetime, constraints or scope),
  preserve the committed snapshot, and use the existing asynchronous path and its
  protection. No partial native application is permitted. Scope escape discovered
  during row construction does not promise to undo arbitrary Dart State effects;
  retain ordinary scheduled work for the existing pipeline.
- **Failed:** an admitted build, layout, materialization or native commit failed.
  Report through the existing error channel and retain its existing failure
  semantics. Never return Complete. Build failures retain ADR-0035's input-driven
  recovery and engine-wide publication barrier; native commit failures retain the
  established native-commit policy. Falling back does not invent an automatic
  retry or override either policy.

A post-admission failure differs from a pre-existing failure barrier, which is
Not admitted. Neither a void callback, `flushPendingNow()` returning true, nor
successful materialization without commit establishes Complete. The native caller
must not treat a failed or refused request as permission to bypass protection.

### ScrollController listeners and event ordering

The request updates internal range geometry without dispatching the ordinary
scroll callback or invoking application ScrollController listeners. Builders still
run Dart application construction code; their side effects remain subject to the
same scope and failure checks. This is not a guarantee of callback-free Dart work.

Listener notification remains on the existing coalesced scroll-event path after
the synchronous request and native commit have unwound. The internal readiness
update must not consume that notification or suppress it merely because its offset
was already observed. Nor may an older coalesced sample rewind the newer native
position. Use the existing event observation/ordering mechanism; if it cannot
express this distinction, return for design review instead of adding another queue
or sequence mechanism. Native events produced by commit keep existing buffering.

### Transport, ABI and lifetime

Use a separately versioned optional **lazy-range preparation capability v1**;
content-button measurement and mutation ABI versions are unchanged. It needs a
synchronous request/result callback, not the ordinary void event dispatcher.
Version 1 C surface (implemented for the approved status-bar scope):

```c
uint32_t natively_ios_lazy_range_preparation_abi_version(void);
typedef int32_t (*NativelyLazyRangePreparer)(
    int64_t viewport_node_id,
    double logical_offset,
    double viewport_width,
    double viewport_height,
    double required_start,
    double required_end);
void natively_ios_set_lazy_range_preparer(NativelyLazyRangePreparer callback);
```

Version 1 uses scalar arguments, so it needs no packed record, buffer allocation
or length/offset fields. The node ID uses the existing signed 64-bit node identity;
all geometry values must be finite, dimensions strictly positive, required_start
not greater than required_end, and the
logical offset within the existing scroll geometry contract. A viewport-size
mismatch with established Dart constraints is Not admitted, not permission to
relayout the application root. No pointers to widgets or native objects cross
the boundary. The registration is owned by the same single active runtime session
as the existing event dispatcher; null unregisters it.

Result codes are fixed: `0` Complete; `1` Not admitted — busy/reentrant or native
commit active; `2` Not admitted — unresolved failure/failed commit; `3` Not admitted
— absent/closed viewport or teardown; `4` Not admitted — invalid or changed
constraints; `5` Not admitted — pending unrelated work or scope escape; `6` Failed
— admitted work raised an error or native application failed. Unknown codes are
protocol failures and never readiness. A missing export or version other than 1
means capability unavailable before registration. It preserves the asynchronous
path and must be observable in diagnostics, not silently reported as Complete.

Complete acknowledges this call's viewport and geometry only. It is not a lease
for subsequent offsets, and no readiness token, request queue or epoch is added.
The native caller observes its current logical position again after the callback
and replaces the coalesced sample. Complete is not retained as readiness for a
later layout; that layout must request its own current physical interval. The callback must not
cause another preparation call while the engine or native application is active.

Calls are platform/isolate-thread-only. Input storage is borrowed for the call;
results are returned by value. Unregister the callback before closing its Dart
callable, engine or native host during shutdown/restart. A missing capability or
incompatible version is explicit Not admitted and retains the asynchronous path.

Both FFI and development transports must invoke the same request handler and
consume the same canonical batch with the same synchronous commit acknowledgement.
An asynchronous-only development transport cannot report Complete; it must report
Not admitted. This is explicit capability negotiation, not alternate row semantics.
Transport equivalence and callback lifetime require tests before admission.

### Existing abstractions and ownership

Existing abstractions inspected: RuntimeSession and engine state; ProductionDirtyQueue
scoped layout configuration; LayoutOwner; LazyScrollViewElement and its range
strategy; NativeControlRootElement materialization/observations; NativeDiffer,
MutationBatch and transport consumers; native scroll delegate lifecycle.

A narrow request/result entry is necessary because the current void event and
full-flush APIs cannot express scoped committed readiness. No new row renderer,
structural layout algorithm, scheduler or navigation coordination owner is proposed.

Ownership analysis:
- Dart owns: widget/State identity, range construction and structural row layout.
- Natively owns: admission, scope checks, canonical commit and truthful readiness.
- Native platform owns: physical offset, gestures, animation and display scheduling.
- Platform requirement being satisfied: visible content must be available when
  UIKit lays out the current viewport without Natively replaying its position.
- Why existing ownership is insufficient: asynchronous preparation may arrive
  after display; the existing broad flush can run unrelated work and listeners and
  does not prove publication.

### Probe acceptance and limits

The disposable probe must use range-only preparation, report refused/failed calls
separately, and restore all temporary source edits byte for byte. Measure the outer
UIKit layout span as well as Dart preparation and canonical native application.
Frame cadence alone is not total frame CPU/render cost; a display-link callback
alone is not proof that a frame was displayed or free of blank rows. Report these
separately and retain capture-rate limitations when comparing to UITableView.
Overlapping flicks must interrupt ongoing deceleration rather than use XCTest
swipes that wait for idle between gestures. Device permission does not convert
incomplete instrumentation into acceptance evidence.

## What may be removed

After readiness and exceptional cases are verified, remove the prepared-window clamp and pending-offset replay for admitted synchronous maintenance. The existing cache prefetch can remain a performance optimization rather than correctness; this amendment authorizes no new prediction. A general native-owned scrolling rule may supersede the special status-top exception. Until then, all existing accepted protections and the active-gesture remap fix remain unchanged.

## Alternatives

- Keep asynchronous gating unchanged: retains demonstrated lag/offset interference and does not meet the owner's target.
- Flush the entire framework inside every scroll callback: rejected; app callbacks, unrelated work, navigation and build failure violate the required scope.
- Predict/jump to the destination or replay animation: rejected; takes ownership from UIKit.
- Native-only row rendering: rejected; duplicates semantics and violates module/transport boundaries.

## Required tests and rollout gates

1. Busy dispatch, committing-native, layout recursion, unresolved build failure, throw, scope escape, teardown, reload/restart and callback lifetime; no partial publication or native offset replay.
2. Scoped range reconciliation with independent identity and geometry assertions; unrelated input and application listeners keep documented ordering.
3. Identical canonical MutationBatch and failure behavior on dev and FFI.
4. Both iOS runtimes: real touch/fling, overlapping repeated flicks, status-top from 500,000, reverse lists, programmatic movement, and native view lifecycle.
5. Frame-by-frame displayed-row comparison with independent UITableView, including settlement, and device release cost including UIKit work. The 8.3 ms budget cannot be spent entirely on preparation.
6. Only after these pass, propose removing the mechanisms above and update normative lifecycle/lazy-viewport/ABI specifications together. No phase completion follows automatically.

Production implementation starts only after owner approval of the boundary amendment and review of the range-only probe. The exceptional-case direction above is approved; the boundary is still Proposed. The earlier broad-flush evidence contains samples above 8.3 ms; the later range-only device captures below include over-budget app-update work. Neither is a performance acceptance claim.

## Range-only follow-up evidence — 2026-10-24

[Release probe record](../tasks/stage_3_appbar_evidence/range_only_preparation_2026-10-24/README.md) records a corrected visible interval covering rows beneath translucent chrome. The original disposable probe disabled cache retention and excluded that interval; this was not a valid visible-content guarantee. The corrected run reached 500,000 and returned to row zero. Outer layout spans peaked at 7.015 ms, but total frame cost, displayed blank-frame comparison and overlapping flicks remain unverified. USB capture was denied. Settled screenshots alone do not close those gates. Direction remains approved; the boundary amendment and production implementation remain unapproved.

## Recorded-video follow-up — 2026-10-24

[Measurement follow-up](../tasks/stage_3_appbar_evidence/range_only_preparation_2026-10-24/measurement_followup/README.md) records twelve passing simulator selections on iOS 27.0 and 26.4, using matched synthesized touch sequences for the range-only prototype and UITableView. All eleven follow-up strokes began during deceleration in each overlap selection. Recorded-frame screening found no Counter white-band candidates, including beneath the AppBar; baseline top candidates include normal large-title expansion. Variable-frame-rate capture and approximate telemetry alignment prevent an exact displayed-freeze claim. The approved USB release run was blocked at Xcode preflight by the locked phone, so neither probe nor production device hitch tables were recorded. Gate 5 remains open; the total-frame budget is not established. Source instrumentation was restored. Direction remains approved; boundary amendment and production implementation remain unapproved.


## USB Animation Hitches follow-up — 2026-10-24

After the owner unlocked the iPhone 14 Pro Max (iOS **27.0.1**), the disposable range-only release probe completed fast flings, overlapping flicks and a status-bar return from logical 500,000. Animation Hitches recorded respectively **0, 2 and 1 hitches**. Overlap hitch durations were 8.345 and 33.341 ms; top was 8.345 ms. Instruments associates the smaller overlap hitch and the top hitch with potentially expensive app updates; matching app-update spans reached 36.824 and 13.675 ms. The other overlap hitch remains unattributed. All eleven follow-up overlap strokes began during deceleration. Top settled at physical -165 with inset 165 (logical zero).

See the [measurement record](../tasks/stage_3_appbar_evidence/range_only_preparation_2026-10-24/measurement_followup/README.md) for exported-table summaries, filtering, attribution limits and production-comparator status. These results supersede the locked-device limitation above for the probe only. Pipeline frame lifetime is not CPU execution time, and phase spans are not summed. The frame-budget gate is **not met** by this probe. Exact displayed-freeze counts remain unresolved because simulator video coalesces frames. No rollout gate or implementation decision is changed.

The clean production comparison remains incomplete: three Instruments attachment attempts failed despite a running app, after a diagnostic fast-fling trace succeeded. Earlier temporary controller setups yielded an empty hierarchy and were excluded. No production overlap/top result or improvement claim is made. This is an evidence limitation, not approval to change production or close gate 5.

## Owner implementation decision — 2026-10-24

The owner approves the request/result boundary amendment and production
implementation **only during the existing status-bar scroll-to-top lifetime**:
`scrollViewShouldScrollToTop` until `scrollViewDidScrollToTop`,
`scrollViewWillBeginDragging`, or teardown. This decision supersedes the earlier
implementation-not-approved statements for that scope only. Touch drags, flings
and every other path retain asynchronous preparation and prepared-window
protection. General synchronous preparation remains unapproved pending attribution
of the overlapping-flick cost and a matched production release comparator.

Implement the optional separately versioned v1 capability above, with the same
canonical mutation transport, admission, acknowledgement and listener-ordering
contract. Requests originate in native layout only while this lifetime is active.
Not admitted and Failed retain ADR-0018's status-top exception: transient
unprepared rows may occur, no offset replay, and neither result means readiness.
No cache disabling, new queue, timer, retry, prediction or replay is authorized.

Physical-device release acceptance and Part B profiling require device approval.
The owner's latest direction is to use simulators for now; those device gates
remain open. Simulator evidence cannot close the release frame-budget gate.


## Owner lifetime correction — 2026-10-24

The owner requires the existing status-top exception to cover only an actual
native animation. `scrollViewShouldScrollToTop` must not activate it when the
physical position is already at or above the adjusted physical top, irrespective
of logical reversal. A content `touchesBegan` ends it, even when the touch never
becomes a drag and UIKit supplies no `scrollViewDidScrollToTop` callback. Existing
did-scroll-to-top, will-begin-dragging and teardown exits remain. Ending adopts
UIKit's position and discards pending prepared offsets. Idle remapping and normal
asynchronous touch preparation/protection resume immediately. No new state,
timer, retry or preparation mechanism is authorized.

## Implementation checkpoint — 2026-10-24

Status-bar-only implementation is in the working tree. Native layout requests
v1 only within the existing scroll-to-top delegate lifetime and outside a native
mutation batch. RuntimeSession, engine state and publication/scope checks refuse
unsafe work. The existing configure/layout/materialize/diff/commit pipeline is
shared; acknowledgement precedes Complete. Borrowed visible requirements include
the physical area behind translucent chrome and are unioned with ordinary cache
retention. Listener and commit-generated event delivery remains deferred to the
ordinary coalesced path. No touch path or offset ownership is extended.

[Implementation evidence](../tasks/stage_3_appbar_evidence/status_top_sync_2026-10-24/README.md)
records both native suites (149 tests, one skipped, zero failures per runtime),
six Dart suites, canonical direct-consumer/FFI batch equivalence and real-touch
normal/reverse status-bar selections on iOS 27.0 and 26.4. Video screening found
zero missing-row-band candidates in those selections and the corrected UITableView
baselines. Encoded-frame holds are reported, not interpreted as display-hitch
counts. The initial mid-animation touch selection did not demonstrate the
required overlap; the [lifetime follow-up](../tasks/stage_3_appbar_evidence/status_top_lifetime_2026-10-24/README.md)
subsequently established real-touch interruption on both runtimes, no Natively
offset writes, zero synchronous requests after ending and ordinary asynchronous
finger scrolling afterward. The two new regression cases fail before the fix;
full native suites now pass 151 tests (one skipped) on each runtime. At physical
top, the independent UIKit fixture delivered neither delegate callback. During
interruption, both runtimes delivered didScrollToTop just before touchesBegan;
omitted completion is covered by the direct regression, not claimed as a runtime
observation. The correction adds no state or timer.

Release acceptance, overlapping-flick attribution and the matched production
release comparator are deferred by the owner's simulator-only instruction.
General synchronous touch preparation remains unapproved; no frame-budget or
Phase 15 completion claim is made.


## Layout-boundary correction — 2026-10-26

The approved status-bar-only scope is unchanged. A lazy viewport whose size is
determined only by incoming constraints now forms its own relayout boundary
even with loose cross-axis constraints. Row adoption, measurement and scroll
virtualisation therefore do not unnecessarily invalidate a surrounding Column.
Actual ancestor constraint changes still escape the viewport scope; no admission
check is bypassed, and busy/failure/reentrancy policies remain unchanged.

[Cause, regression and simulator evidence](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/status-return-layout-boundary.md)
records the fail-before/pass-after case and four deep returns per runtime on
iOS 26.4 and 27.0. Every sampled post-preparation viewport was covered, including
behind translucent chrome; zero complete blank-body candidates were detected in
the recorded runs. This is bounded debug correctness evidence, not universal
absence of blanks or release frame-budget acceptance. General synchronous
preparation remains unapproved; no new state, ABI or ownership change is added.

Owner verification (2026-10-26): the owner tested the correction on their physical
iPhone in profile mode and reports scroll-to-top working correctly. This is not
an instrumented release-performance measurement and does not expand the approved
synchronous-preparation scope.

## Proposed amendment — scroll-indicator relocation (2026-11-17)

Status: **Accepted** — the owner approved it and its implementation on
2026-11-17 ("Approve, implement"). The device-acceptance items in "Required
before implementation is accepted" remain to be recorded below.

### Problem

On iOS, dragging the scroll indicator quickly up and down a long list makes the
indicator trail the finger in Natively; UIKit's indicator does not trail. The
owner reported it and felt it on the iPhone 14 Pro Max (iOS 27.0.1, profile build,
100,000-row chat list, about 15 million points tall).

### Evidence

Owner-driven sessions on the device. A passive touch recorder in the disposable
coverage probe logged the finger's window position, and the probe logged the
indicator's centre on every committed frame. The probe gate log recorded every
prepared-window hold.

| Session | Finger speed, p90 / top | Indicator off the finger's path | Gate holds |
|---|---|---|---|
| UITableView | 1,548 / 2,289 pt/s | 0–1 pt | (no gate) |
| Natively, current | 3,929 / 6,867 pt/s | up to about 53 pt | 2,155 |
| Natively, probe below | 4,167 / 5,595 pt/s | 0–1 pt | 7 (3,469 prepared) |

Cause, measured on the current build: frames whose indicator trailed by 5–15,
15–30 and 30+ pt had median hold shortfalls of 0.18M, 0.51M and 0.93M list points,
equal to the indicator's shortfall converted at the list's 22,160 points per
indicator point (0.18M, 0.51M, 0.93M). The longest hold, 1.2M points, is 54
indicator points. At these speeds UIKit moves the logical position by about
700,000 points per callback, beyond any prepared window, so the prepared-window
clamp holds the list one or two frames short on almost every callback.

The probe (`0332a4d`, `perf/ios-scroll-parity`) requested v1 preparation at the
destination before clamping. The probe session showed no wrong or blank rows. Scripted fast-scrollbar Instruments runs on the same build with the probe off and
on: hitches 4 and 6 against 2 and 1 (33 and 50 ms against 17 and 8 ms);
main-thread time 12.3 and 11.8 s against 12.3 and 12.4 s. The earlier probe that
prepared on every layout pass with the clamp off nearly doubled main-thread time
and showed wrong rows in about 3% of moving frames; this scope does neither in
the recorded runs.

Limits: one device and runtime (iOS 27.0.1); two Instruments runs per variant;
iOS 26.4, reversed and horizontal lists, and lists whose rows vary widely in
height have not been measured.

### Proposed decision

Extend the approved v1 request beyond the status-bar scroll-to-top lifetime to
one more narrowly classified case: **a tracked relocation**.

A request is made from `scrollViewDidScroll` only when all of these hold:
- UIKit is tracking a touch (`isTracking`);
- the logical position UIKit has just set lies outside the prepared window;
- it moved at least one viewport extent since the last observed position;
- no native mutation batch is active and no status-bar return is active.

The required interval is the full physical bounds at UIKit's current position,
mapped as for the status-bar case, including content beneath translucent chrome.

Finger drags do not qualify: each touch-move callback moves the content by the
finger's movement, far less than a viewport (about 57 pt per 120 Hz frame at
6,800 pt/s). Decelerations and programmatic or animated position changes are not
tracked and keep the current path. UIKit exposes no public signal for
scroll-indicator dragging, so classification uses observable movement only.

On **Complete**, when UIKit's current position lies inside the resulting prepared
window, Natively adopts that position without writing the offset and reports it
on the ordinary coalesced scroll-event path (a deferred sample before the
request and the current position after it, as in the status-bar case).

On **Not admitted**, **Failed**, or Complete with the position still outside the
window, the existing prepared-window protection applies unchanged. Unlike the
status-bar exception, no unprepared rows are admitted for this case.

All other v1 contract terms apply unchanged: admission and scope checks, result
codes, no lease or readiness token, one request per callback, no nested
preparation, listener ordering, transport equivalence, and callback lifetime.
No new state, queue, timer, epoch, prediction or offset replay is added.

### Ownership analysis

- Dart owns: widget/State identity, range construction and structural row layout.
- Natively owns: classification of the relocation, admission and scope checks,
  canonical commit and truthful readiness, and the fallback protection.
- Native platform owns: the touch, the scroll-indicator interaction, the physical
  offset and display scheduling. Natively writes no offset on Complete.
- Platform requirement being satisfied: when UIKit relocates the viewport during
  its own indicator drag, the rows for that position must be drawable in the same
  frame, without Natively holding UIKit's position back.
- Why existing ownership is insufficient: asynchronous preparation arrives a frame
  or more later, so the clamp moves UIKit's indicator away from the finger. This is
  Natively overriding an interaction UIKit owns.

Existing abstractions inspected: the v1 lazy-range preparer and its Dart handler
(`bootstrap.dart`, `NativelyEngine.prepareVisibleRange`, `LazyScrollViewElement`),
`NativelyScrollView.scrollViewDidScroll`, `preparedBounds`, the pending prepared
offset and its release, the status-bar request in `layoutSubviews`, and
`dispatchScrollCoalesced`. No new abstraction is necessary; the amendment adds
one more admitted call site for the existing request.

### Required before implementation is accepted

1. Native tests on iOS 27.0 and 26.4:
   - a tracked jump of one viewport or more outside the window requests once, and on Complete keeps UIKit's offset with no clamp write;
   - results 1–6, or Complete with the position still outside the window, clamp exactly as today;
   - tracked movement under one viewport, decelerating, programmatic and animated changes, an active mutation batch and an active status-bar return make no request;
   - the required interval is correct for vertical, reversed and horizontal lists.
2. The existing v1 Dart, transport-equivalence and lifetime tests stay green; a Dart test that a qualifying request leaves application listeners on the coalesced path.
3. Device: owner indicator sessions and scripted Instruments A/B (at least four runs per variant) on iOS 27 and 26, comparing indicator trailing, wrong and blank rows, hitches and main-thread time against UITableView; finger drags and flings unchanged against the current build.
4. `docs/SUPPORTED_SURFACE.md` and the lazy-viewport specification updated after the tests pass.

The prepared-window clamp remains for every other path. Removing it is not
proposed.

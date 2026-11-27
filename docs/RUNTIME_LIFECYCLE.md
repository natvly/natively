# Runtime Lifecycle, Events, Scheduling, and Reentrancy

## Purpose

This specification describes when Natively mounts widgets, handles events and
applies updates to native views. Flutter Zero supplies the initial Dart runtime
and tooling. Natively defines the scheduling and lifecycle described here.

## Lifecycle phases

```text
bootstrap
mount
idle/event processing
framework flush
hot reload/reassemble
hot restart/reset
shutdown
```

## Bootstrap

Conceptually:

```text
native application starts
    |
    v
Flutter Zero/runtime initialises
    |
    v
RuntimeAdapter initialises Natively
    |
    v
host capability/environment handshake
    |
    v
Dart main()
    |
    v
runApp(...)
    |
    v
synchronous host/session admission
    |
    v
ordinary runtime frame: app configuration → build → layout → materialise
    |
    v
initial MutationBatch commit → native content root attachment → readiness
```

## Platform thread

The initial Flutter Zero architecture documents Dart execution on the platform thread.

Natively MUST verify this for the pinned runtime revision in the feasibility spike.

Natively must not expose the platform-thread assumption as an undocumented accident.

The runtime adapter reports/guarantees the threading contract required by the engine.

## Native UI rule

All UIKit and Android View creation/mutation occurs on the platform UI thread.

## Event ingress

Native controls generate events.

Conceptual path:

```text
PlatformObject
    |
    v
native host
    |
    v
event ABI/runtime ingress
    |
    v
Natively event dispatcher
    |
    v
registered Dart callback
```

## Core event decision

Natively does **not** perform a framework commit in the middle of an arbitrary native event callback.

Preferred contract:

```text
native event begins
    |
    v
Dart event callback
    |
    v
application mutates State
    |
    v
mark dirty / schedule work
    |
    v
Dart callback returns
    |
    v
native event stack unwinds
    |
    v
Natively framework flush
    |
    +--> rebuild
    +--> reconcile
    +--> layout/measurement as required
    +--> native-state diff
    +--> MutationBatch commit
```

This avoids accidental recursive native -> Dart -> native framework commits.

### Events produced during a native commit

Some imperative native mutations can synchronously cause platform callbacks while
`apply_mutations` is still on the stack. Programmatic scrolling is the canonical
example: changing a native scroll offset can immediately emit `scroll`, and a
zero-distance/terminal animation can immediately emit `scrollAnimationEnd`.

The C/FFI callback still copies its borrowed payload synchronously, but the engine
must not invoke application/framework callbacks while in `COMMITTING_NATIVE`. It
queues those copied events transaction-locally. On successful native commit the
engine first advances the committed snapshot and acknowledges staged mutation
callbacks, returns to `IDLE`, then dispatches the queued events in arrival order.
If the commit fails, events produced by that failed commit are discarded.

This preserves both rules:

```text
platform callback may be synchronous
framework event dispatch may not re-enter COMMITTING_NATIVE
```

## Immediate native calls

Some APIs may require synchronous return values or immediate platform operations.

Those APIs must be explicitly classified.

A synchronous native call from inside an event callback is allowed only if:

- it is specified as reentrant-safe
- it does not start an uncontrolled nested framework flush
- memory ownership remains valid
- platform thread requirements are satisfied

## Reentrancy guard

The engine should maintain an explicit dispatch/commit state machine.

Conceptually:

```text
IDLE
DISPATCHING_EVENT
FLUSHING_FRAMEWORK
COMMITTING_NATIVE
RESETTING
```

Illegal transitions should assert in debug/test mode.

Example:

```text
DISPATCHING_EVENT -> COMMITTING_NATIVE
```

is normally prohibited for a full framework commit.

## Scheduling

`setState` marks an Element dirty and schedules framework work.

It does not synchronously rebuild the entire app.

The runtime adapter provides the mechanism to schedule the next framework flush.

The engine owns what work happens during that flush.

## Framework flush order

Initial target:

```text
1. process dirty Elements
2. reconcile
3. update layout/native desired state
4. perform required intrinsic measurements
5. layout dirty roots
6. materialise/diff native state
7. build MutationBatch
8. commit MutationBatch
9. clear completed dirty flags
```

The exact implementation may evolve, but ordering changes require tests and potentially an ADR.

### Framework error reporting

The runtime reports scheduled and native-requested flush failures at the
operation that owns the work. The diagnostic includes the original exception and
stack. Build failures capture the innermost available widget ancestry before
mount cleanup. Layout failures use the failing layout node and its widget owner
when present. Synchronous native event failures include the event, node and
available widget ancestry. Buffered events pass through the same owner and a
failed callback does not discard the other events in that batch.
FFI delivery enters the Dart Zone that registered the bridge. It remains
synchronous. Errors thrown during dispatch are managed framework failures.
An independent Future started by an application callback uses that Zone's
ordinary uncaught-error policy.

ChangeNotifier and ScrollController report a throwing listener with its
original exception and stack, then continue the current notification.
Malformed FFI event names and root environment snapshots report at the
ingress boundary before invalid data affects the application tree.

For a rejected ordinary publication refill, the diagnostic identifies the
failed admission condition. A managed native debug build can also identify
where the candidate widget was constructed. A reused widget can carry the
position from an earlier source revision. The throw stack remains the source
for where the rejection occurred. Other builds and widgets without creation
metadata still report the admission condition and available ancestry.
See [ADR-0039](adr/0039-wireless-debugger-runtime-correction.md).
Managed native debug can also report an available build, layout or event
owner's construction site. A rejecting native commit remains the primary
failure when the existing cleanup handler also throws. Managed flushing
reports both throws in order. Direct flushing propagates the primary.

A failed flush does not acknowledge a successful frame or publish an invalid
projection. Work generated during an active reconciliation or layout drain
does not request a duplicate drain. Existing invalidation and recovery rules
still apply. For live UIKit preparation, subsequent measurements of a failed
candidate do not request another build while the native host restores the
previous route. The transaction associates the failure independently of
diagnostic formatting. The diagnostic includes the presentation and route name
when available. Only the verified restoration acknowledgement may cross the
failed-projection barrier, and native release still gates disposal (ADR-0035).

Natively prints one diagnostic for each managed failure. Applications can
register an isolate-local `setFrameworkErrorObserver` callback to receive
`FrameworkErrorDetails` with the original exception and stack. The callback
runs in its registration Zone. A synchronous throw or returned Future failure
from the observer produces a separate diagnostic. Passing `null` clears it.

This changes delivery for applications that collected managed failures through
`runZonedGuarded` or `ZoneSpecification.handleUncaughtError`. Move collection
of managed failures to `setFrameworkErrorObserver`. Keep Dart Zone handling
for independent application async errors. Explicit synchronous callers can
still catch synchronous admission errors, including `runApp` setup failure
after cleanup. Initial and repeated app builds run in the ordinary scheduled
frame. The latest pending root configuration is applied before other dirty
builds and root layout. A request made during configuration is eligible in a
following frame. The initial native root attaches only after the first
successful application projection, and an attachment failure withholds
readiness. A corrected request can recover on the same session. A restart
invalidates pending frames and cancels startup before application inflation.
Returned navigation Futures still reject if their operations fail.

### Measured descendant configuration during layout

[Accepted ADR-0035](adr/0035-layout-local-descendant-configuration.md) permits
bounded descendant configuration inside the existing layout step. Generic
Scaffold bars are measured first; its widget adapter configures actual body
MediaQuery, completes affected active descendants through the existing dirty
queue, then lays out the reconciled body. The transaction remains Rebuild →
Layout → Materialise → Commit, with one transaction-wide rebuild allowance.

The public `LayoutBuilder` uses that same scope at its box layout position.
The callback reconciles its child within the scope, then the layout node
releases the scope before laying out that child. Nested builders use successive
scopes. Ordinary notifications can invalidate a layout callback, and the
callback reads its constraints only during layout.

Scope membership uses active Element ancestry. Existing depth/FIFO records and
deduplication apply, including pending scoped work when media is equal. Outside
work is retained and rejected after the current callback unwinds. Recursive queue,
engine and LayoutOwner flushes are rejected; permissions close in finally.
Unresolved build/layout, exhausted allowance or failure prevents materialisation
and commit. Inherited notification finishes affected snapshot fan-out before
rethrowing the first error; failed retained dirty descendants and failed layout
remain unresolved until fresh affected input permits another build attempt.
Build failure alone must not schedule another frame. Unrelated Dart updates may
rebuild, but all native commits for this engine are withheld until recovery;
no successful-frame callback is issued for a withheld flush. Existing native
interactions remain platform-owned. Operations needing new Dart publication
wait. This applies equally in debug and release (ADR-0035). Arbitrary State effects are
not rolled back. No second scheduler, global rebuild phase, geometry cache,
extra commit, environment channel or native interaction owner is introduced.

The owner-approved ADR-0035 root handoff stages finite viewport constraints in
the existing LayoutOwner without executing layout. Initial bootstrap attaches
the root, stages constraints and establishes the materialiser before the ordinary
engine flush; native mount/readiness follow its successful commit. Environment
delivery updates root/inherited configuration before staging the latest viewport
and requesting the existing coalesced runtime flush. The initial dirty drain
delivers current media before measurement, including same-viewport media updates.
First layout accepts staged constraints with no previous root constraints. Layout
acknowledges a staged request only after successful applicable execution; failed
work retains the latest constraints and boundary for ordinary retry, without
native publication. Staging during active layout is rejected. No standalone
bootstrap transaction or out-of-transaction layout permission is admitted.

## Event coalescing

Multiple state changes before the next flush may coalesce into one framework pass.

Do not promise one rebuild per `setState`.

## Native event identity

Callbacks are registered by stable event identity associated with NativeNode identity.

Replacing a Dart callback should not require recreating the native control.

## Synchronous events

Examples may include:

- button press dispatch
- certain validation callbacks
- native measurement requests in the opposite direction if architecture requires them

Every synchronous event API must document:

- call direction
- allowed thread
- reentrancy
- payload ownership
- whether Dart may mutate State
- when resulting framework work is flushed

## Asynchronous events

Events originating outside the platform thread must be marshalled safely through runtime ingress.

Temporary native pointers must never outlive the callback frame.

## Hot reload

Hot reload is reassembly, not reset.

Required semantics:

- preserve compatible State
- preserve valid Element identity
- preserve valid NativeNode/PlatformObject identity
- rebuild/reconcile with newly loaded code
- relayout only when needed
- commit resulting canonical mutations

A compatible mounted Navigator remains the same Element and native owner across
reassembly. Reload does not trigger scoped retirement. Actual removal of a
Navigator from the committed Element tree does: the Navigator becomes logically
absent immediately while its native-owned route branch remains leased until the
ADR-0025 `navigatorReleased` proof permits disposal.

## Hot restart

Hot restart is a complete Dart application reset coordinated with the native host.

Required reset includes:

- framework trees
- dirty queues
- pending callbacks/work
- logical native tree
- host NodeId registry
- Natively-owned native hierarchy
- event registrations

Then `main()` boots a fresh application.

Restart invalidates old navigation epochs and any pending scoped-retirement
request. It resets the whole host before Dart disposes its tree; it does not
send individual `retireNavigator` commands for every mounted scope. Late
completion from an old epoch has no authority over the new session.

## Shutdown

Shutdown must:

- reject new framework work
- unregister callbacks
- clear native registry
- release owned native resources
- terminate runtime-owned Natively state cleanly

Whole-session shutdown uses the same host teardown boundary. Individual
Navigator release events are required for ordinary subtree removal while the
application remains running, not for destruction of the entire session.

## Required tests

- native event -> setState -> deferred flush
- multiple setState calls coalesce safely
- callback replacement preserves native identity
- illegal nested commit is rejected
- synchronous allowed operation is reentrant-safe
- background-origin event marshals correctly
- hot reload preserves compatible State
- hot restart clears all application/runtime state

## Phase 4 implementation

`RuntimeAdapter` and `RuntimeSession` in `natively_runtime` implement only deferred/coalesced scheduling and lifecycle coordination. They depend on the engine and supplied callbacks; they import neither dart:ffi nor framework/layout/widget packages. The concrete Flutter Zero adapter in `examples/counter` contains `dart:ui` restart hooks and the reassemble service extension (while `spikes/flutter_zero/spike_app` remains strictly the Phase -1 feasibility spike).

The `examples/counter` runner prepares its native platform container before engine startup, mounts a genuine Counter under the widget-side NativeControlRoot, establishes Dart layout, and connects the existing DelegateNativeTreeMaterializer. An initial batch creates the logical content node before an explicit mount call. UIButton events enter FfiEventBridge synchronously, pass through NativelyEngine.dispatchEvent, and invoke the latest Button callback. Timer scheduling defers the resulting flush until event ingress unwinds. If a non-scroll user callback reaches its first `await` before scheduling framework work, RuntimeSession also schedules a coalesced no-op Dart event-loop turn so the queued microtask continuation resumes after the synchronous native callback returns. Repeated wake/flush requests coalesce independently.

Reassemble marks the retained Element subtree for rebuilding and schedules a flush. Restart/shutdown closes native event ingress first, resets the host to release native presentation ownership, then disposes Elements and resets engine state. If the host reset callback fails, the stopped session retains Dart resources and an explicit close retries cleanup; queued work remains disabled. Queued callbacks observe the closed session and do no further work. Host reset also clears its dispatcher pointer; stale NativeCallable pointers are never intentionally retained across restart. Native changes still require rebuilding the app.

This is the narrow Counter integration, not a general runApp/service/plugin system. Automatic scheduling for arbitrary external application work beyond the demonstrated event/reassemble paths is not yet promised. Runtime unit tests cover coalescing, reassembly and cancellation/reset ordering; host tests cover callback/root clearing; RunnerTests in `examples/counter` covers the actual UIKit event-to-deferred-Dart-flush path. Interactive hot reload/restart and physical-device validation of this new slice have not been performed in this run.

## Transactional application bootstrap repair

The concrete Flutter Zero adapter now lives behind `RuntimeAdapter` in the
`natively` composition package (ADR-0008), rather than the Counter application.
ABI, platform-thread and readiness checks precede native side effects. The
composition root remains private until lifecycle installation, initial scheduling,
commit and content mounting succeed. Failure closes callbacks/hooks and resets the host before tearing down
owned Elements and engine state. Failed child inflation
unmounts a child whose initial build threw before its parent recorded ownership.

The pinned Flutter Zero hot-restart registration is required. Missing capability
fails loudly; the standalone VM stub reports absence. The adapter unregisters its
exact restart listener during cleanup. The VM reassemble extension is registered
once and dispatches through a replaceable callback cleared on teardown.


## Status-bar synchronous visible preparation (ADR-0043)

During the existing iOS status-bar scroll-to-top lifetime only, native layout may
request a synchronous visible interval through optional capability v1. This is a
classified range request, not ordinary application event dispatch or a full-root
flush. RuntimeSession rejects closing/closed sessions; the engine rejects busy,
recursive, unresolved-failure and unrelated/scope-escaping work. Geometry must
match an already established viewport. The request borrows that viewport's visible
interval for scoped configure/layout/materialization and the ordinary canonical
diff/commit/acknowledgement pipeline. Complete requires all intersecting rows,
including behind translucent chrome, acknowledged by the consumer.

Cache retention remains unchanged. The physical observation updates internal
viewport state without calling ScrollController listeners on the native layout
stack. Native samples before and after the call replace the existing coalesced
sample, preventing an older sample from rewinding the observed position. Listeners
run through the ordinary scroll-event path; commit-generated application events
remain queued until an ordinary engine drain. No extra scheduler or retry is added.

Not admitted and Failed are never readiness. They retain asynchronous preparation
and the approved status-top transient-row exception, with no native offset replay.
Touch scrolling retains its existing asynchronous preparation and prepared-window
protection. Native lifecycle termination, teardown and callback unregistration keep
the existing status-top boundaries; no general synchronous touch path is admitted.

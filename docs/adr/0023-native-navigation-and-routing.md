# ADR-0023: Native navigation and routing

- **Status**: Accepted by explicit project-owner approval on 2026-09-26
- **Date**: 2026-09-26
- **Phase**: 14
- **Naming amendment**: [ADR-0029](0029-native-app-api-naming.md) replaces the
  planned `NativelyApp` spelling with `NativeApp`; navigation ownership is unchanged.
- **Depends on**: ADR-0002, ADR-0003, ADR-0006, ADR-0007, ADR-0008,
  ADR-0010, ADR-0016, ADR-0020, ADR-0021 and ADR-0022

## Context and inspected owners

The application currently has one `NativeControlRootElement`. It allocates native
IDs, tracks native elements, stages additional mutations with commit callbacks,
records observed editing state and coordinates focus. It cannot be mounted below
another element. Navigation must not create a second application root per page.

`NativeHostElement`, the existing materializer, `NativeTreeSnapshot` and
`NativeDiffer` already own native node projection and reconciliation. The engine
appends additional canonical mutations and defers native events during transport
commit. Transport success is synchronous consumption, not completion of a native
animation. ADR-0022's observed-property overlay prevents editing feedback loops;
structural navigation needs explicit transaction acknowledgements in addition.

`BuildContext` already supports inherited scopes. Element/State and keyed child
reconciliation own widget identity and hot-reload preservation. `FocusClient`,
`FocusNode` and the native editors already own focus and editing. Extend these
owners rather than introducing parallel element, focus or rendering systems.

No `Navigator`, `Router`, `Route` or `NativeApp` implementation existed when this
decision was written.
The iOS bootstrap installs a plain host UIViewController whose view is the native
root. Android installs a `NativelyViewGroup` in a plain `android.app.Activity`.
The Android application currently has no production Fragment or Material
dependency. Generated projects reuse the counter application's platform scaffold.

## Decision

### Modules and dependency direction

- `natively_widgets` owns Navigator, its inherited scope, mounted route elements,
  route lifecycle, results and the public router-driver contract. Navigator must
  operate without the built-in Router.
- The built-in Router is policy in `natively_widgets`, depending only on the public
  driver contract: URI matching, names, guards, redirects and desired pages.
- `natively` owns `NativeApp.router` composition and platform-location ingress
  through the existing session/bootstrap. It accepts the public driver interface.
- `natively_native_model` owns platform-neutral navigation commands and events;
  `natively_ffi` encodes them. Both transports consume the same commands.
- The existing platform hosts own native presentation adapters. Layout and
  framework packages acquire no UIKit, Android, FFI or runtime dependency.

New navigation abstractions are necessary because no current abstraction owns a
route stack or native controller presentation. Native IDs, materialization,
transport, event dispatch, focus and application bootstrapping are reused.

### Identity, stack and results

Dart owns the committed logical stack. Each entry has a stable logical key, a
monotonic route-lifetime ID and a separate presentation ID. Results belong to the
route lifetime, not its key or native view. Reusing a disposed key cannot inherit
an old result or callback. Presentation kind is not part of logical identity.

Navigator validates unique keys and compatible page types. Declarative updates
retain the compatible common prefix and reconcile changed suffixes through the
existing keyed element machinery. Identical configurations emit no presentation
command. Removed content remains mounted until native presentation no longer
references it; only then can ordinary detach/delete/dispose run.

Push returns a typed nullable result future. Explicit pop supplies the value;
native dismissal, removal and logical route replacement settle the outgoing result
with null. A logical route replacement ends the outgoing route lifetime. A
presentation replacement preserves that lifetime and does not settle its result.
A type mismatch is rejected before mutation. Each lifetime has one settlement
record. Duplicate native terminal events are harmless; explicit invalid app
operations report a framework error. Restart tears down the old isolate/session
and cannot deliver old results to a new session.

Navigator resolves the nearest inherited scope, with explicit root lookup and
missing-scope behavior. Direct operations do not require a Router. Path/name
operations delegate to the attached public driver or fail clearly if absent.
Exact Flutter-like signatures remain subject to the mandatory baseline audit;
this ADR does not approve illustrative roadmap syntax as a compatible API.

### Committed, staged and native state

Each Navigator distinguishes three records:

- **Committed configuration**: the last successfully settled logical stack and
  revision. Stack queries, canPop, router location and committed lifecycle reports
  read this record.
- **Staged configuration**: the active transaction's desired configuration, based
  on a captured committed revision. Incoming entries may be mounted and
  materialised here, but are not committed routes. Their presentation/visibility
  callbacks, autofocus, input and accessibility activation remain gated.
- **Native presentation state**: the host's preparation, attached containers and
  temporary transition state for that transaction. It is a projection, not another
  logical stack, and may temporarily contain both incoming and outgoing roots.

Successful native settlement atomically promotes the staged configuration and
increments the committed revision before delivering application callbacks.
Preparation and transport acceptance never promote it. Rejection or rollback
abandons staged-only entries after native release; it does not dispose retained
committed entries. A push that never commits completes its pending operation/result
future with the reported navigation error, not a successful null route result.
Native user cancellation has no staged incoming route and settles no route result.

### Legal presentation topology and compatibility

Phase 14 admits a non-empty base stack of pages with at most one terminal modal
or sheet. The first route must be a page. A modal or sheet has the immediately
preceding page as its presenter. Stacked overlays and pages within an overlay are
not admitted. Validate the entire desired topology before allocating native work.

A deep link or path resolving to a modal or sheet must also resolve the valid
base-page presenter required by this topology; otherwise resolution fails before
native presentation begins.

| Current topology / request | Contract |
| --- | --- |
| Page top; push page | Native page push |
| Page top; push modal or sheet | Present one overlay |
| Overlay top; push any route | Reject incompatible topology |
| Overlay top; pop/remove overlay | Dismiss overlay; reveal its presenter |
| Overlay top; logical route replacement with page | Explicit transaction: dismiss overlay, then push replacement page |
| Overlay top; logical route replacement with modal/sheet | Explicit transaction: dismiss old overlay, then present replacement |
| Declarative update changing pages under an overlay | Dismiss overlay, reconcile base pages, then present desired terminal overlay if any |

The ordered operations in the final three rows are one logical transaction: no
intermediate stack is committed or exposed as a router location. A failure must
restore the entire prior projection or follow the fault contract below. No adapter
may insert additional logical routes or independently choose another ordering.
Removing the only base page is invalid. Removing another base page while an overlay
exists uses the declarative ordering, preserving a valid presenter throughout.

Presentation compatibility is separate from logical compatibility. With the same
logical key and compatible page/widget type, all page/modal/sheet kind changes are
presentation replacements **provided the resulting topology is legal**. The route
lifetime, result future and mounted element/State survive; the presentation ID
changes. The content root remains owned by the same native registry and is moved
only after the previous presenter releases it. No route removal/disposal/result
completion occurs merely because its presentation changes. A new presentation
reports presented/visible only after settlement. Same-kind updates retain the
presentation ID when the existing owner remains valid. Changing presenter ownership
also replaces presentation identity. Retired presentation IDs cannot act on the
retained lifetime. Incompatible widget/page types follow logical route replacement and
receive a new lifetime, even if their logical key is reused.

### Native mechanisms and dependency decision

iOS uses a correctly contained UINavigationController for page presentation,
UIViewController presentation for modals and UISheetPresentationController for
sheets. Navigation bars remain hidden. The existing host controller remains the
application root and explicitly supplies presentation ownership to the host;
the adapter must not guess it from arbitrary responder-chain traversal.

Android uses AndroidX FragmentActivity/FragmentManager for page ownership and a
full-screen AndroidX Fragment for `RoutePresentation.modal`, with Material
public Material `BottomSheetBehavior` composition for sheets, under the
explicit native scrim/outside-target ownership boundary below. AndroidX Activity back dispatch and
Fragment predictive transitions provide native back interaction. Native library
transitions are used; no Dart animation or manually imitated sheet is admitted.

This proposal admits AndroidX Activity, Fragment and Transition plus Material
Components as narrowly scoped native-host dependencies. Exact compatible stable
versions, transitive dependencies and minimum platform requirements must be
recorded and tested before implementation commits. It does not admit Material
widgets or visual design APIs in Dart, or an Android Navigation Component router.

Only the active presentation group owns a back callback. A platform without
predictive progress support uses its ordinary native back behavior. Supported
Android versions must exercise real predictive cancel/commit, including sheets.
Platform capability gaps must fail explicitly rather than invoke a fake fallback.

#### Material sheet back ownership (approved 2026-09-26)

##### Owner-directed stock Material ownership amendment — 2026-11-19

The owner directed that Material 3 Expressive define the complete Android sheet
behavior, including its modal wrapper. This supersedes the host scrim/outside and
back-forwarding policies below for the Android sheet. Use the app-themed public
`BottomSheetDialog`: retain its defaults for collapse/hide, outside cancellation,
accessibility, window motion, scrim and predictive Back. Do not install a second
Back listener, force skipCollapsed, or require every dismissal to pass HIDDEN.

The focused stock MDC 1.14 device probe on API 37 establishes that outside
cancellation can dismiss without HIDDEN, drag and predictive commitment dismiss
once, and predictive reversal leaves the same dialog present with no cancellation
or dismissal callback. The native dialog's actual dismissal is the route-removal
observation. Natively opens/settles its native transaction at that observation;
transient native progress does not require a Dart transaction or cancellation
event when the logical route never changed. Programmatic removal requests native
dialog cancellation and waits for dismissal; invocation alone is not settlement.

Retain only existing route binding/preparation, measured viewport publication,
staged publication visibility, session cleanup and one dismissal acknowledgment.
Use the existing presentation viewport; Material owns its own insets and the
route reports actual remaining local overlap. Retained appearance updates may
re-resolve current native tokens because the Activity handles uiMode without
recreation; they must not replace the editor, route, behavior or interaction.
Validate stock parity and integrated exactly-once release independently. The
historical fourteen checks below remain evidence of the prior composition, not
requirements to reproduce its policy. No public API or ABI change is admitted.

For Android Material sheets, the Natively native host may own the single effective
native back callback. It forwards start, progress, cancellation and invocation
directly to public `BottomSheetBehavior.startBackProgress`, `updateBackProgress`,
`cancelBackProgress` and `handleBackInvoked` respectively. Material owns all visual
predictive behavior. Native observation also coordinates the captured transaction,
route lifetime and presentation identities; Dart never animates gesture progress.
The stock BottomSheetDialog automatic listener must be disabled before registering
the host callback and must remain disabled throughout its registration lifetime.
Unregister the host callback when its presentation loses ownership or is released.
Ordinary back on older platforms uses the corresponding public Material behavior
without fabricated progress. Native dismissal/settlement remains the sole commit
signal; invocation alone is not completed dismissal.

Use only public APIs. No reflection, private Material API, transform inference,
polling or Dart-driven animation is permitted. Disabling stock back handling must
not silently lose admitted native drag, outside dismissal, accessibility or IME
semantics; their integration is subject to the remaining native checks. This is an
explicit project-owner amendment to callback ownership, not approval for a second
back owner or an alternate sheet renderer. Continue under this decision unless the
public Material APIs fail to support the arrangement in actual integration.

#### Material modal composition (production integration approved, 2026-09-26)

Where the stock `BottomSheetDialog` wrapper couples outside dismissal to its
unwanted automatic back listener, the native Android presentation host may own
only the modal scrim and native outside-tap target. A public Android/AndroidX
dialog and CoordinatorLayout may compose a public `BottomSheetBehavior` without
constructing the stock Material dialog. Material alone owns sheet positioning,
dragging, hiding, state transitions, accessibility dismissal and predictive-back
visual behavior. The single native host back callback forwards the four public
Material predictive methods directly; IME/platform priority remains intact.
Dart owns no scrim interaction, gesture animation, progress inference or duplicate
navigation state.

An outside click requests `STATE_HIDDEN`; it must not remove the dialog or route.
Outside, drag, accessibility and back converge on the same terminal Material
hidden-state settlement path, guarded against duplicate settlement. Invocation
or an intermediate state is not terminal settlement. The native modal window and
scrim must prevent interaction/accessibility traversal into underlying content;
inside-sheet taps must not dismiss.

The original approval was limited to disposable probes. All fourteen checks have
passing evidence in the Phase 14 capability report. The project owner subsequently
cleared this capability gate and explicitly authorized production integration
under this same ownership boundary. Production acceptance must still prove actual
transaction, preparation, lifecycle, editing and native settlement integration. Reflection, private APIs
or resources, copied Material internals, setter-order tricks, another back owner,
transform/pixel inference and custom predictive animation are forbidden. If the
composition requires Natively-owned sheet motion, drag handling or Material
internal behavior, stop and report rather than expanding this decision.

#### Mandatory Android compatibility/capability matrix

Before committing dependencies or beginning their production integration, record
and review a concrete matrix in the Phase 14 task specification. Dependency-family
approval here does not establish capability. Every supported API range must have
an explicit row; split ranges wherever native behavior differs. Record:

- minimum/target/compile API levels and supported device API range;
- exact stable AndroidX Activity, Fragment, Transition (or justified absence), and
  Material Components versions, resolved transitive graph and compatibility limits;
- ordinary page back and predictive page back;
- modal dismissal/back and bottom-sheet dismissal/back;
- start/progress/cancel/commit availability for each presentation kind;
- ordinary native behavior on platforms without predictive progress;
- official capability evidence and the concrete emulator/device checks required
  to verify each claimed behavior.

Do not fill gaps with inferred version compatibility, a fake progress animation,
Dart gesture handling or a silent platform-range reduction. An unavailable required
behavior or incompatible dependency blocks integration and requires an explicit
ADR/scope decision. No matrix row is considered verified solely by a mocked event.

### Presentation roots and layout

Route content remains in the single native node registry and element tree. A
presentation container boundary associates a route root with its native
controller/fragment. Ordinary child mutations must not reparent that root out of
its presentation owner. Full batch validation checks those ownership edges.

Native presentation reports route-local bounds, safe areas and keyboard overlap
using a versioned metrics event. Dart lays out that route's children within those
constraints and supplies its inherited environment. Global device dimensions are
not a fallback for an unmeasured sheet. Initial presentation is staged until real
container bounds are available; it must not introduce a second render traversal.

#### Android sheet content measurement — owner approved 2026-11-19

For Android sheets only, keep the native parent's finite measurement offer
separate from the actual visible viewport and its insets. Dart structural layout
receives tight offered width and loose height bounded by that native offer;
short content returns its extent and intentionally expanding content may fill
the offer. Existing frame mutations return that extent to the sheet content
host. Native measurement resolves it within the parent constraints and requests
ordinary Material layout. Pages, full-screen modals, search and iOS keep their
existing tight presentation roots.

The offer comes from the actual native measure specs, never global device size
or the previously returned content height. Visible MediaQuery geometry remains
observational; it must not become a shrinking upper bound that prevents growth.
Inset/IME changes remain platform measurements, without subtracting insets twice.
Sheet content frames remain relative to the raw offered content origin; clipping
does not translate the content to follow a dragged viewport.
Material alone retains opening state, peek, position, drag and settling. No
behavior-state setters, synthetic detents, widget-type inspection, second layout
tree or synchronous native-to-Dart layout reentry are admitted.

Extend the existing versioned navigation metrics event only as needed to carry
the independent offer; preserve decoding of existing metrics and reject malformed
extensions. The existing generation/content-ready lifecycle and scheduled layout
remain the owners. Validate direct short, expanding and changing content against
stock Material, including growth/shrink, IME/insets and stable settlement, plus
ordinary page regressions. This amendment supersedes the tight-root interpretation
of the clipped viewport rule for Android sheets, not its observed-geometry rule.

#### Android clipped content viewport clarification — owner approved 2026-10-09

The project owner explicitly approved this bounded clarification for Phase 15B.
An Android route's effective content viewport is the intersection of its actual
native bounds, ancestor clipping and containing window. A collapsed Material
sheet may have a legitimate off-window raw tail. Report the positive measured
visible width/height through the existing route metrics, with system/IME edge
regions intersected once against that viewport. Ordinary clipping is not IME
obstruction. Preserve the viewport's origin relative to the raw route through
the existing native content-root coordinate mapping; Dart child frames remain
relative to that content root. Fully clipped/unmeasured containers do not publish
zero or guessed metrics or qualify as content-ready.

Material still owns the raw container, position, state, gestures, animation and
dismissal. Natively owns viewport measurement/conversion and ordinary scheduled
content layout. Changed visible geometry/insets use the existing pre-draw
publication, equality deduplication and idle pending-work flush, including after
entry release. This does not add Dart sheet animation, change transaction/back/
retirement/identity ownership, or modify route NATE v2 or mutation ABI v5.
Unclipped routes retain their previous bounds and zero additional origin.

[Approved scope and evidence](../tasks/phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction).

#### Preparation and measurement handshake

Use the following transaction-correlated ordering for each incoming or replaced
presentation; all messages also carry the presentation ID and metrics generation:

1. **Prepare container**: create and associate the real native controller/fragment
   and its presentation container with its actual presenter/window. The platform
   may need to begin its genuine native presentation/preparation lifecycle to
   establish authoritative geometry. This is allowed; beginning that lifecycle
   is distinct from producing the first user-visible transition frame. Preparation
   does not transfer active input ownership or commit the logical stack.
2. **Publish measured metrics**: at a public pre-first-visible-frame boundary,
   capture actual route-local bounds, safe areas and keyboard overlap and send
   them through the existing event bridge. A prepare acknowledgement alone does
   not imply metrics readiness.
3. **Ordinary layout/materialization**: stage the incoming subtree in the existing
   element tree and schedule ordinary Natively work under those constraints. Where
   the platform boundary requires synchronous completion, consume that pending
   work through the existing pipeline after event dispatch unwinds and while the
   engine is idle. Never nest a flush inside an active flush/native mutation commit,
   introduce a private route traversal, or use a second layout engine. Native
   container measurement is not Dart child layout.
4. **Attach content**: commit normal node/frame/property mutations and attach the
   complete route root to its native owner. Content-ready applies only after that
   batch succeeds for the current metrics generation.
5. **Permit the first visible transition frame**: recheck transaction, revision,
   ownership and metrics generation against matching content-ready before allowing
   visible presentation. A platform-specific begin/release operation may release
   postponed entry, or the platform may continue its already-started preparation
   lifecycle after the synchronous boundary returns. This is not a requirement for
   one platform-independent presentation API call after content-ready.

No user-visible presentation frame may use guessed or stale route geometry. If
metrics change before that frame, invalidate readiness and run ordinary layout
again at the platform's supported boundary. Never animate empty content and
populate it afterward, use a device-size estimate, perform a hidden completed
presentation, imitate the platform transition, or use an asynchronous continuation
that loses the first-frame guarantee. Native presentation remains platform-owned;
Dart owns route-child layout. Committed navigation state changes only on native
settlement. Later metrics changes use ordinary relayout under native ownership
without restarting/replaying the transition. Failed/abandoned preparation releases
only its staged resources after acknowledgement.

These rules govern successful preparation; failed push preparation follows Option C in the [accepted 2026-10-13 amendment](#accepted-correction-current-generation-readiness-and-recovery--2026-10-13).

The capability investigation must prove authoritative metrics → ordinary layout
→ attachment → first visible frame for each mechanism, including changed metrics
before visibility. If no public boundary can uphold this ordering, that remains
an architectural blocker requiring review, not permission to relax the handshake.
The project owner explicitly approved UIKit `viewIsAppearing(_:)` as the initial
preparation boundary on 2026-09-26. Capture actual geometry there, return from the
synchronous metrics dispatch, and consume ordinary pending work while idle before
returning to UIKit. Later native layout/inset changes use the same ordinary metrics
and relayout path. This approval does not waive the handshake or remaining tests.

The project owner also approved replacing Android full-screen DialogFragment with
a full-screen AndroidX Fragment on 2026-09-26, following the native capability
probe. FragmentManager owns its native transition and predictive back through
supported AndroidX seekable transitions. Observe its back-stack lifecycle without
installing a competing back callback or issuing a second pop. The modal remains a
terminal overlay in the logical topology, with the preceding page as presenter;
sharing the Fragment mechanism does not turn it into a logical page. Native back
stack entries are a projection of accepted transactions, never a second logical
routing authority. Preserve presenter content/identity and gate input and
accessibility according to committed coverage. Postponed entry must establish
measured metrics and normal content readiness before release, just as for pages.
The approved public Material behavior composition is the selected sheet mechanism.

On 2026-09-26 the project owner approved a narrow Android **page** back-admission
exception, subsequently extended to cancelled outcomes. After FragmentManager’s
accepted interaction reaches a terminal commit/cancel outcome and while it awaits
Dart acknowledgement, Natively may register one temporary enabled `OnBackPressedCallback` ahead of
FragmentManager to consume additional back interactions. FragmentManager remains
the owner of every accepted page transition and all predictive visuals. The guard
must never pop, animate, forward gesture progress or mutate navigation state.
If the guard accepts `handleOnBackStarted`, it remains enabled until that same
interaction reaches `handleOnBackCancelled` or `handleOnBackPressed`, even when
acknowledgement arrives meanwhile. Acknowledgement without an active guarded
interaction removes the guard immediately; otherwise its terminal callback
removes it after consuming that interaction. If acknowledgement is still pending
at the terminal callback, it remains available to consume subsequent attempts.
IME/platform priority remains native. Failure, reset and session teardown clean
up the guard. This exception does not authorize guarding an active accepted page
transition or Material sheet callbacks. Install the guard before emitting terminal
settlement to Dart, never before the accepted interaction reaches its outcome.
Production admission still requires the relevant runtime checks.

### Transaction and acknowledgement protocol

Extend the canonical mutation protocol and its ABI version. Each navigation
command identifies session epoch, Navigator ID, expected revision, transaction
ID, affected route lifetimes and presentation IDs. Encode deterministic delta
operations rather than resending every retained entry on each change.

There are distinct stages:

1. Validate the entire batch and expected navigation revision before side effects.
2. Synchronous transport acceptance records the command exactly once.
3. Native presentation settles asynchronously and emits committed, cancelled or
   failed with the same identities and actual presentation revision.
4. Dart acknowledges settlement, releases retained exits and permits the next
   presentation transaction. Transport acceptance alone never disposes an exit.

One presentation transaction is active per Navigator. Native interaction acquires
that slot with an identity-bearing start event. Progress stays native; Dart may
observe it but never projects progress or replays the stack. App commands received
during an interaction wait and are revalidated against the settled stack. Async
router intents can resolve meanwhile but cannot bypass this serialization.

Native cancel leaves the logical stack, result and mounted content unchanged.
Native commit validates the captured top lifetime and base revision, adopts the
observed removal exactly once, and schedules cleanup only. It must not send a
second pop/dismiss command. Duplicate acknowledgements are ignored using completed
transaction identities. Old-epoch callbacks are discarded. Unknown callbacks in
the current epoch produce diagnostics without guessing which route to remove.

#### Queue and revision revalidation

All imperative commands, resolved router configurations and reentrant callback
requests enter the same ordered queue. Enqueue captures an operation ID, source
revision and explicit target lifetime where applicable. A context-free pop binds
to the committed top at enqueue time; it must never accidentally pop a newly
revealed route later. Callers wishing to act after another push must wait for its
committed lifecycle/operation acknowledgement before targeting that route.

After settlement and state adoption, queued work is revalidated one item at a time
against the new committed revision, current topology, target lifetime and policy
state. FIFO applies to non-superseded imperative operations. A changed revision
requires revalidation, not automatic failure or blind replay:

- An identical desired configuration is a successful no-op with no native command.
  Repeated removal of an already removed lifetime is a stale-target error, not a
  successful second removal.
- Invalid topology, changed target eligibility or an absent target lifetime rejects
  that operation with a deterministic error without changing the current stack.
- Push retains its explicit destination but recomputes placement against the current
  valid topology; it cannot silently dismiss a newly presented overlay.
- Newer router generations supersede unresolved or queued older router intents;
  superseded operations report cancellation and cannot publish configurations.
  Already begun native transactions settle first, then the latest intent is
  revalidated. New imperative navigation also invalidates older unresolved router
  work so a late guard cannot overwrite a newer direct action.

Callbacks are dispatched after state adoption. Their commands enter this same
queue, never execute inline, and receive no special exemption from revalidation.
Queue processing stops while any preparation or native interaction owns the slot.

#### Failure stages and recovery

| Stage/outcome | Required behavior |
| --- | --- |
| Validation or transport rejection before preparation | No presentation change; reject operation, retain committed configuration/revision |
| Preparation failure before begin | Release staged container/content after native release; reject operation; retain committed routes and input ownership |
| Normal interactive cancellation | Successful cancellation outcome, not an error; preserve stack, revision, results, mounted content and active editing ownership |
| Failure after begin with verified rollback | Native acknowledgement proves restoration of prior presentation IDs/order/owners and release of staged resources; reject operation without changing committed stack/results |
| Native projection cannot be proven, including failed rollback or lost terminal acknowledgement | Fault Navigator; retain referenced resources, stop queued execution and report diagnostic; require explicit reset |

Only unprovable divergence faults the Navigator. A prepare failure whose cleanup
cannot prove the prior projection follows the final row. A timeout is not proof of
rollback or permission to resend begin/pop. Recovery may query transaction status
through the same protocol; it must not guess success from visual disappearance.
For multi-step presentation replacements, rollback covers every completed substep.
Existing committed route results remain pending on recoverable failure; the failed
navigation operation receives the error. Normal cancellation emits its lifecycle
outcome once and does not dispose or settle an existing route.

Programmatic operations therefore retain their pre-transaction committed
configuration until successful native settlement. Byte layout, validation limits,
event tags, status/rollback evidence and ordering must be specified in
FFI_ABI/MUTATION_ORDERING before code.

### Lifecycle and Phase 13 integration

The internal state machine distinguishes insertion, presentation, visibility,
coverage, reveal, interaction start/cancel, committed pop, removal and disposal.
Application callbacks execute only after state adoption, through existing deferred
event dispatch. Reentrant navigation queues another intent rather than mutating
the active transaction. Exit disposal occurs once after native release.

Covered routes stay mounted but are excluded from focus traversal, autofocus,
accessibility interaction and native autofill eligibility. Preparation alone never
makes the current route inactive. At committed coverage/removal, its native editor
relinquishes input ownership through existing editing/focus mechanisms. Preserve its controller text and selection;
adopt native composition termination through the ADR-0022 observation path.

Interactive start does not detach input, clear composition or replay focus.
Cancellation preserves the current editor and its native interaction. Commit
performs the ownership handoff once. Reveal does not unconditionally reopen the
keyboard; an explicit valid focus request may do so after settlement. Existing
iOS heuristics that treat any presented controller as a text-service interaction
must be narrowed so navigation presentation cannot suppress real focus loss.

### Router, guards and continuation

The public driver receives navigation intents and produces immutable desired
configuration through the same Navigator operations used by the built-in Router.
It observes committed configurations for location synchronization after native
back. An alternative-router test must use only exported public APIs.

Nested relative route definitions produce the matched ancestor hierarchy, not
nested Navigators. No unmatched '/' page is implicitly inserted. Validate route
names, sibling ambiguity and inherited parameter collisions up front. Use Dart
URI encoding/decoding; expose repeated query values without silent data loss.
Malformed locations yield deterministic routing errors and leave the committed
configuration intact. The built-in Router's unmatched-location behavior is
specified by [ADR-0030](0030-router-location-and-driver-contract.md).

Path and named requests share one matcher and policy pipeline. Push appends the
resolved destination suffix after its retained matched ancestors; replace performs
a logical route replacement of the current tail; go reconciles the whole desired
hierarchy. Duplicate identities
must be explicitly resolved or rejected, never silently duplicated. Exact public
operation shapes and the repeated-destination policy require the API/spec audit.

Evaluate ancestor guards before child guards, supporting allow, deny and redirect,
with sync or async decisions. Re-run policy for explicit reevaluation and every
new location intent, including cold/warm deep links. Direct imperative routes
carry their own route policies; an arbitrary widget is not automatically protected
by an unrelated path definition. Redirects run through the same pipeline with a
visited-location set and bounded depth. Denial leaves the committed stack intact.

Each intent has a generation. Every async continuation checks that generation
before publishing state; a newer intent supersedes older unresolved work. Preserve
the original destination in an explicit continuation value across redirects.
Resumption creates a fresh guarded intent, consumes the continuation once and
does not bypass authorization policy. No authentication service is built in.

### Deep links and runtime lifecycle

Reuse existing iOS application/scene URL and universal-link entry points and
Android launch intents/onNewIntent. Feed normalized URI events into the existing
session bridge, with one pending initial location available before router startup
and sequenced warm events afterward. Deduplicate overlapping platform delivery by
ingress identity, not URI alone, since reopening the same URI is legitimate.

#### Ingress identity and delivery ownership

The native application composition root owns a single location-ingress coordinator
shared by its platform callback entry points. On accepting a new platform delivery,
it allocates an immutable identity `(host-incarnation, delivery-sequence)` before
normalization or forwarding. The sequence is monotonic within the host incarnation;
the incarnation changes when that coordinator is recreated. It is not a URI hash,
a time window or an identity invented independently by each adapter.

The first designated owner of a platform delivery creates its envelope. Forwarding
that delivery through application/scene/host/bridge layers passes the same envelope
and identity; subscribers never allocate another identity. Where platform callbacks
cannot supply a shared delivery token, the bootstrap must designate one authoritative
ingress callback for that lifecycle path and make overlapping callbacks forward-only
or non-consuming. It must not infer equivalence from matching URIs. Separate genuine
platform deliveries always receive separate IDs, even for the same URI.

Cold launch creates the envelope when launch options/scene connection or the initial
Android intent is consumed. Keep it in the coordinator's initial slot until the Dart
session accepts it; retries and an equivalent forwarded warm notification reuse the
same envelope. Each later onNewIntent or designated iOS URL/activity delivery creates
a warm envelope. Sequence order is retained across the initial and warm channels;
a warm delivery never reclassifies itself as initial because Dart is still starting.

Identity lives from ingress through bridge acceptance and routing outcome. The
coordinator tracks monotonic delivery acknowledgement and pending envelopes so
retries do not reroute consumed deliveries; resolved payloads can then be released.
Dart treats duplicate IDs idempotently and preserves ordering of genuinely distinct
IDs. Session epoch is carried separately: hot reload preserves delivery state; hot
restart invalidates old session callbacks and does not replay consumed links.
Unconsumed envelopes may be rebound to the new session with the same ingress ID.
Process/host recreation starts a new incarnation and any new launch delivery gets
a new identity. Platform tests must demonstrate one-consumer ownership for both
scene/application callbacks and Android launch/onNewIntent, as well as two distinct
openings of an identical URI.

Application configuration owns accepted schemes/hosts and external-to-internal URI
mapping. The framework must not invent app domains or signing/association files.
Cold and warm links use the same guards and reconciliation. A later warm intent
supersedes unresolved initial routing. No second engine or launch pathway is added.

Compatible hot reload preserves mounted Navigator State, route lifetimes and
native identities. Explicit route-definition changes trigger ordinary validated
reconciliation. Hot restart increments the session epoch, cancels native adapters,
removes owned presentations and clears queued callbacks before the new app mounts.

The session epoch is allocated in the native process, not in an isolate-local
Dart counter. The existing host reset allocates a fresh positive signed-63-bit
epoch; allocation must not wrap or reuse identities across host instances in the
same process. A reset leaves the epoch unavailable until native cleanup completes. Teardown
requires a fresh positive epoch before disposing Dart content; failed native
cleanup retains the stopped session for explicit retry. Bootstrap reads it
synchronously through the host C ABI after reset
and supplies it to the single application root. Reload, repeated runApp and
environment updates retain that root's epoch. This implements the session identity
above without another runtime, transport or per-route application root.

## Alternatives considered

- A native router as authority: rejected; competes with the Dart stack.
- Ordinary animated views as pages/sheets: rejected; imitates native interaction.
- One NativeControlRoot/session per route: rejected; duplicates existing ownership.
- A global Navigator singleton: rejected; breaks nearest-scope semantics.
- Replaying the full stack after native pop: rejected; risks duplicate transitions.
- Immediate exit deletion at command acceptance: rejected; native animations retain
  those views until settlement.
- Implementing all Android behavior with deprecated platform Fragments: rejected
  as the default design; does not provide the chosen modern predictive-back and
  bottom-sheet integration.

## Consequences and deferred scope

This changes the ABI, native host scaffolds and presentation ownership boundary;
acceptance is required. The application still has one bootstrap, one element
tree, one materializer and one canonical mutation pipeline.

Phase 14 includes page/modal/sheet mechanics, results, native interactions,
routing, guards, links and focus integration on both hosts. It does not include
Scaffold, navigation chrome, configurable sheet detents, visual design systems,
state restoration, stateful tab shells, independent branch stacks, nested modal
Navigators or adaptive presentation policy. Basic nested scope lookup is tested
without claiming those deferred presentation features.

## Validation and reversal conditions

Acceptance requires the implementation and verification sequence in
`docs/tasks/phase_14_navigation.md`. Passing a Dart protocol fake cannot establish
real platform interaction behavior. Both hosts must prove interactive start,
cancel and commit with actual platform transitions and Phase 13 editing state.

Revisit this decision if platform adapters cannot uphold transactional release,
predictive interaction or native input preservation, or if route-local metrics
require violating Dart layout ownership. Any changed ABI, dependency or ownership
decision requires an amended ADR; tests must not bless an approximation instead.

## Required amendment acceptance tests

In addition to the original phase acceptance matrix, verify:

- staged incoming content can exist while all public stack queries still observe
  the previous committed revision; settlement promotes once;
- for successful preparation, actual measured metrics precede ordinary layout,
  attachment and the first visible frame, with no empty first frame or guessed
  container size;
- every legal topology-table row and rejected overlay push behaves identically
  at the logical level on both hosts;
- every legal cross-kind replacement preserves lifetime/State/result and changes
  presentation identity; illegal topologies fail before native mutation;
- queued redundant, invalid, absent-lifetime, superseded and reentrant operations
  follow the same revision revalidation rules;
- every failure-table row produces its specified result, cleanup and fault state,
  distinguishing ordinary cancellation from failure;
- forwarded duplicate delivery uses one ingress identity while repeated genuine
  deliveries of the same URI use distinct identities, across initial/warm startup;
- the Android matrix is complete before dependency changes and its claimed native
  capabilities are verified before the phase is declared complete.

## Approval

The project owner explicitly approved the amended ADR on 2026-09-26, including
the ABI extension and Android dependency direction. The prerequisite API audit,
capability matrix and measurement-handshake verification remain mandatory.
Acceptance does not claim that Phase 14 is implemented or verified.

The 2026-09-26 follow-up approval explicitly selects full-screen AndroidX Fragment
for Android modals and UIKit `viewIsAppearing(_:)` preparation. All remaining native
capability gates remain mandatory before production implementation.

The final 2026-09-26 approval clears the native capability production stop and
authorizes incremental production Phase 14 integration. Disposable evidence and
negative controls remain intact. No broader native ownership is authorized, and
Phase 14 remains incomplete until its production acceptance requirements pass.


### Approved controller-managed chrome preparation handoff — 2026-10-13

The owner approved this narrow lifecycle extension and its implementation. The
previous preparation blocker is resolved by this approval; the historical failure
and proposed alternatives above remain evidence, not the current stop condition.

Before pushing each incoming page, the existing asynchronous preparation turn
samples the current navigation-controller viewport as a **provisional** first
route measurement. One ordinary runtime frame mounts/reconciles the destination
and commits its AppBar configuration while the controller is still outside the
stack. UIKit therefore receives the destination's actual navigation item and
bar/no-bar intent before `pushViewController` or `setViewControllers`; an absent
AppBar remains a genuine no-bar route. This owner-approved ordering correction
supersedes publishing that first page measurement in `viewIsAppearing`, which
hid and then showed the bar during a visible-bar push. The provisional viewport
is not authoritative destination geometry and cannot attach content. Bare modal
and sheet presentations retain their appearance-time provisional measurement.
`NativelyIosHost` validates the entire shadow tree and associates each frameless AppBar with exactly one eligible page root before any
native mutation. The existing `NativelyPageNavigation` configures that route's
`navigationItem` and destination-based managed-bar visibility. Bare presentations
and duplicate or missing route associations fail validation.

After that frame returns, UIKit starts the page transition with known chrome.
In `viewIsAppearing`, UIKit completes layout of the existing navigation controller
and route. The route controller publishes a distinct authoritative
measurement generation, even if its environment values equal the provisional
values. A second ordinary runtime frame lays out/materialises current content.
`NavigationTransactionCommit` withholds iOS content-ready/begin for generation 1;
the native route rejects that provisional generation as well. Current-generation
and actual-geometry guards remain mandatory. Android's first-generation protocol
is unchanged. This is bounded preparation using the existing route environment,
not a new packet, renderer, recursive flush or polling loop.

No provisional content is attached to the route. Content-ready attaches the
retained presentation root only after authoritative layout, and begin remains
subject to the existing transaction/publication guards. Failure follows existing
rollback/fault handling and cannot admit provisional or stale geometry. Staged
navigation uses the same authoritative generation before publication; subsequent
native environment changes use the existing generation delivery and dirty queue.

UIKit owns navigation-bar geometry, safe areas, transitions and appearance.
AppBar is route configuration in the existing platform-node registry, not a
UIView. Its retained native items remain keyed and callback-addressed as before.
Scaffold consumes the actual aggregate native top safe inset once for normal
body layout, or retains that occupied top region as body padding when extending
behind the bar. No standalone bar height is allocated. Non-null iOS
`toolbarHeight` is rejected; Android Toolbar allocation is unchanged.

Verification must prove the provisional/authoritative ordering, rejection of
stale readiness, first visible geometry, rollback/restoration, route association,
retained item identity and genuine controller-managed visual/navigation behaviour
before claiming completion. Visible-bar routes use UIKit navigation; ADR-0024's
custom no-chrome fallback applies only while the managed bar is hidden.

### Accepted amendment: resting body below an ordinary iOS AppBar

Coordinating review approved the ordinary-page placement correction on
2026-11-28. With `extendBodyBehindAppBar: false`, a Scaffold with a managed
UIKit AppBar uses the current residual UIKit top safe inset to start the body
below the bar when no designated automatic content scroll belongs to that body.
This includes a scroll that opts out of the native association. The measured
body consumes that top padding once. An explicit SafeArea can still apply its
own top minimum and other residual edges. The AppBar itself occupies no Dart
rectangle. With `extendBodyBehindAppBar: true` the body starts at the local top
and the residual inset remains available for explicit use.

The route's existing automatic primary scroll keeps its full viewport and
UIKit-owned resting inset with either flag. A supported, direct unbounded
multiline editor keeps its existing automatic adjustment when the flag is false.
UIKit continues to own its bar, scrolling and transitions. Dart derives the
structural body constraints and residual media through the existing measured
slots and bounded refinement described in [ADR-0035](0035-layout-local-descendant-configuration.md#accepted-amendment--ordinary-ios-appbar-body-placement).
This amendment covers ordinary pages. The
[content-only sheet amendment](#content-only-ios-scaffold--approved-in-coordinating-review)
adopts the same placement for its fitted Scaffold. The ordinary-page rule
supersedes the historical non-scroll placement described in the
readiness inventory below. The [task record](../tasks/ios_appbar_body_rest_2026-11-28.md)
records runtime verification.

### Accepted correction: current-generation readiness and recovery — 2026-10-13

**Status: Accepted — Option C, by explicit project-owner decision on 2026-10-13.
Production changes are not authorized by this documentation update.**

The owner-approved guarantee is:

> a push is reported successful, and the logical stack committed, only after current-generation content has been attached by a successful commit; a failed preparation is reported as failed and the previous page restored, with restoration reported only after it is observed; if restoration cannot be observed, fault. A failed destination may be briefly visible before recovery; this is no longer claimed otherwise.

For this push-preparation failure contract, this amendment explicitly supersedes
any earlier wording in this ADR that promises failure cannot affect visibility.
It no longer guarantees:

- that an unready or failed destination never becomes visible;
- that the visible stack remains untouched throughout a preparation failure;
- zero empty/failed-page frames, or a specified maximum frame count or duration
  before recovery. “Briefly” is not a measured numerical bound.

Current-generation readiness, successful attachment/commit, observed restoration
and fault reporting remain required. This decision neither accepts failed
preparation as successful nor treats a restoration request as observed restoration.
The investigation and alternatives below are retained as the decision's rationale.

The [AppBar task record](../tasks/stage_2_native_app_bar_api_preimplementation.md#ios-27-failed-preparation-rollback-observation--2026-10-13)
records recovery after an unready destination reaches `didShow`. That establishes
a lifecycle ordering problem, not the duration of visible empty pixels.

#### 1. What actually failed, and which failures are real

`NavigationPageTests.testProductionPagePreparationCommitAndNativePop` deliberately
sets `withholdReadiness = true` (line 981 in the investigated working tree). The
frame receiver returns at line 914 after receiving the new geometry generation,
instead of sending content-ready and BEGIN. Thus the `deferred27.log` failure is
**test injection by withholding readiness**, not an observed application layout
exception or evidence that ordinary successful pushes fail on iOS 27.

The same ordinary preparation path nevertheless contains real fallible work:

| Cause / existing source owner | Possible in an ordinary push? | Present outcome and evidence limit |
| --- | --- | --- |
| Application route/build/layout/lazy-child code throws; invalid constraints or measurement inputs | Yes. `ComponentElement.performRebuild`, `NavigationPresentationRoot` and engine layout propagate failures. Geometry-dependent application code can succeed at generation 1 and fail at generation 2. | No framework ErrorWidget replacement exists on this path. A failed flush cannot establish current content-ready. If control returns to native appearance without readiness, preparation requests recovery. The prior screen may return; visibility before recovery is not guaranteed. No such ordinary application failure was reproduced in this investigation. |
| Native intrinsic measurement, materialisation, mutation validation or native commit fails | Possible with invalid input, a framework/native defect, or resource failure; not established in the healthy demo. `NativelyEngine.flush` rejects invalid remaining work and rethrows failed commits. | No successful readiness acknowledgement should result. Native recovery/fault handling applies if the process remains operational. A crash is outside recoverable navigation guarantees. A populated registry or return from the void frame callback proves neither attachment nor a successful commit. |
| Runtime frame cannot flush because it is closed, has no pending work, or the engine is not idle | `RuntimeAdapter.flushPendingNow:104` has these real refusal paths. **No healthy ordinary-push path reaching them was demonstrated.** Page preparation is deliberately dispatched after the originating commit, and metrics normally mark pending work before the frame request. | It returns false; bootstrap's frame receiver does not turn that into readiness. Non-staged `viewIsAppearing` checks readiness immediately and requests recovery if absent. It does not indefinitely wait for the scheduled flush. Reentrantly flushing is not a valid repair. |
| Busy/scheduled runtime, slow layout, GC pause | Scheduling can be delayed. However, current metrics/frame dispatch and Dart work run synchronously on the platform thread; the appearance callback directly consumes eligible pending work. | Slow synchronous work stalls the UI thread, rather than letting UIKit independently advance while a background generation-2 build finishes. Deferring a flush during commit is a real engine rule, but ordinary preparation already avoids that originating commit. No additional ordinary asynchronous readiness race was established. |
| Geometry or transaction changes between publication and ready | Possible when geometry genuinely changes; stale identity/generation/sample checks are real. `publishMetrics`, `acceptsReady` and Dart metrics validation reject mismatches, retired identities, invalid sizes/insets or obsolete generations. | Readiness for the wrong destination/geometry cannot authorise success. Recovery or fault is possible if valid readiness is absent. The ordinary synchronous path is usually stable; a generation-2 mismatch was not reproduced here. Staged publication intentionally permits later readiness and is a separate lifecycle, not proof that an ordinary push can wait. |
| Hot reload during a push | Development only. Reassembly marks existing work through the runtime adapter. Same-thread execution prevents arbitrary interleaving inside a synchronous flush. Changed application code can still throw when it is next built. | The exception/refusal paths above apply; no separate mid-flush reload failure was established. Hot restart closes/resets the runtime/session and is not an ordinary push requiring restoration of the old application. |
| Memory pressure | No memory-warning handler that withholds/defer generation 2 was found in the relevant native/runtime owners. | A GC pause can stall execution; a recoverable allocation error falls under failed work; OS termination loses the process. **No evidence that ordinary memory pressure alone creates this readiness failure.** Navigation cannot promise rollback after process termination. |
| Host closure, lost/invalid presentation geometry, stale events or broken event transport | Existing validation/closure paths can prevent progress, but indicate teardown, changed ownership or a defect, not the normal healthy push. | Rejection, recovery or a fault rather than false successful settlement. Exact rendered outcomes were not reproduced for each path. |

This is the source-level inventory of mechanisms that can prevent current
readiness, not a claim to have injected every possible application exception.
Asynchronous application data is not itself failed readiness: an application may
successfully build loading content. The cost of the guarantee should be judged
against genuine fallible layout/commit and lifecycle validation, **not** against
a claim that the injected failure is routinely occurring in the examples.

**Rendered evidence limitation.** The earlier `deferred27.log` records a restore
request around 478190.111, `didShow` for the unready page around 478190.593, and
`didShow` for the restored page around 478190.597. Approximately 482 ms from the
restore request to the unready `didShow` is **not a blank-screen duration**.
Callbacks do not count displayed frames.

On 2026-10-13 the unchanged focused test was copied with current native sources to
a disposable Swift package and rerun on iPhone 18 Pro Max / iOS 27.0
(`394B2939-328F-412D-9199-74C45E9164E6`): **1 test passed, 2.365 s**. A simultaneous
simulator recording was attempted. This hostless `xctest` run's windows did not
replace the foreground Notes application on the recorded display. The resulting
video has one frame (0.066667 s), showing Notes, and cannot reveal the failed test
route. Furthermore, this state test uses visually empty route roots.
**Whether an empty destination is actually displayed, and for how many frames,
remains unverified; the answer is not “zero frames”.** A visible application-hosted
fault reproduction with identifiable pages would be needed to answer that.
No test source was changed to manufacture that evidence under this task's boundary.

Current run, recording, source copies and results:
`/tmp/natively-handshake-options-20261013/{fault27.log,fault27.mp4,fault27.xcresult,probe}`.
Prior ordering evidence remains in `/tmp/natively-rollback27-20261013/deferred27.log`.
These temporary artifacts are diagnostic evidence, not repository acceptance.

#### 2. Final geometry still has Dart consumers

Primary-scroll integration delegates adjustment of the selected route scroll view
to UIKit. It does not remove actual route bounds or all inherited media from Dart.
The following covers framework consumers found in the first-layout path, and the
public application escape hatch that prevents an exhaustive list of app usages.

| Consumer / existing owner | Uses padding or related final geometry | Still needs actual route media? |
| --- | --- | --- |
| `SafeArea`, `safe_area.dart:55–73` | Selected `padding` edges; bottom `viewPadding` with `maintainBottomViewPadding`; transforms descendant residual padding | Yes outside an already-consumed scope. An explicit SafeArea is still an admitted Dart structural-layout request. |
| `Padding`, `padding.dart` | Only its explicit EdgeInsets; it does not read MediaQuery automatically | No inherent dependency. Application-supplied `MediaQuery.paddingOf` values do depend on actual media. There is no separate automatic Padding widget. |
| `ListView` / `GridView` through `BoxScrollView`, `scroll_view_internal.dart:67` | Null padding normally consumes main-axis media padding; transforms descendant media | Selected automatic iOS primary scroll has zero Dart automatic safe padding and consumes descendant top/bottom media instead. Other vertical/horizontal scrolls, opt-outs, nested scrolls and Android retain their existing Dart rules. |
| `SingleChildScrollView`, `single_child_scroll_view.dart:68` | Explicit padding only; automatic primary scope removes descendant top/bottom padding | It does not independently add default safe padding. Explicit descendants/application media consumers outside that consumed scope still need actual values. |
| `Scaffold`, `scaffold.dart`, body configuration and `_ScaffoldBar` | Generic top-slot SafeArea, bottom-slot media transforms, keyboard `viewInsets`, bottom extension padding from measured bar/residual padding | Managed iOS AppBar consumes no Dart top slot and adds no synthetic top scroll padding. Generic bars and remaining bottom/keyboard/extension work still require actual local geometry and residual media. Null body background or lack of explicit SafeArea does not automatically inset arbitrary non-scroll content. |
| Scaffold floating action | Existing SafeArea and content-bottom/keyboard placement | Yes, independently of the primary scroll's native adjustment. |
| `MediaQuery` residual transforms | `removePadding` / `removeViewInsets` preserve the meaning of consumed regions | Need a valid actual source snapshot; a transform is not an alternative geometry source. |
| `NavigationPresentationRoot` | Actual finite route width/height and environment for the first constrained subtree | Yes even where UIKit consumes safe padding. Primary scrolling does not remove route size constraints. |
| Application `MediaQuery.of`, `paddingOf`, `viewPaddingOf`, `viewInsetsOf` and derived layout | Any admitted widget construction, explicit Padding or custom layout based on these values | Yes. Natively cannot assume all user bodies ignore safe areas or cannot throw after media changes. |

`primary_scroll.dart` selects per route, in tree order, excluding nested viewport
candidates. Automatic consumption is limited to the designated primary scroll
with managed iOS chrome. Focus visibility (`scroll_visibility.dart`) and text-field
keyboard visibility also read insets, but are subsequent reveal/interaction work,
not additional initial safe-padding owners. Appearance/text-scale reads are
separate environment dependencies. No public API change is proposed here.

#### 3. Supported lifecycle and primary-source precedents

**UIKit.** Loading a detached destination does not establish its eventual safe
area. [`loadViewIfNeeded`](https://developer.apple.com/documentation/uikit/uiviewcontroller/loadviewifneeded())
loads its hierarchy; [`safeAreaInsets`](https://developer.apple.com/documentation/uikit/uiview/safeareainsets)
depend on its actual position/containment.
[`viewIsAppearing`](https://developer.apple.com/documentation/uikit/uiviewcontroller/viewisappearing(_:))
is an appearance notification, not a veto of an already requested
[`pushViewController`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/pushviewcontroller(_:animated:)).
No supported pre-push authoritative destination-layout admission boundary was
identified in the reviewed APIs.

Reuse the completed four-combination bar/no-bar probe in
`/tmp/natively-prepush-geometry-20261013`; it was not rerun:

| Observed configuration | iPhone 17 Pro / iOS 26.0 | iPhone 18 Pro Max / iOS 27.0 |
| --- | --- | --- |
| Detached bounds assigned from container; layout completed | 402 × 874; safe insets all zero | 440 × 956; safe insets all zero |
| Actual contained destination after nav/route layout in `viewIsAppearing`, visible bar | (116, 0, 34, 0) | (116, 0, 34, 0) |
| Same, hidden bar | (62, 0, 34, 0) | (62, 0, 34, 0) |
| One focused test, four combinations | Passed, 2.806 s | Passed, 2.402 s |

The initial iOS 27 probe failed four assertions when reading immediately on
callback entry without that layout; its log remains preserved. These measured
values are not proposed constants or borrowed geometry, and do not prove that
failed content cannot appear.

**Flutter 3.47.2**, verified at pinned revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`:

- [`ComponentElement.performRebuild`](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/widgets/framework.dart#L5823-L5874)
  catches build/update-child failures, reports them and substitutes
  `ErrorWidget.builder` output. This is actual error content, not rollback of a
  native controller transition.
- [`RenderObject.layout`](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/rendering/object.dart#L2894-L2940)
  catches and reports resize/layout errors. It does **not** universally replace
  a failed layout subtree with an ErrorWidget or guarantee valid resulting
  geometry. Build-error recovery must not be advertised as complete layout-error
  recovery.
- [`TransitionRoute.didPush`](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/widgets/routes.dart#L337-L350)
  starts its animation controller independently of a Natively-style
  current-geometry content-ready acknowledgement. These sources establish no
  automatic route rollback on child build/layout failure. No Flutter fault
  recording was run here; they do not prove a particular failed frame's pixels.

**react-native-screens**, reviewed upstream revision
`0017c1d5a4df209e49c7e5396042155008db4c74` (source precedent, not a Natively dependency):

- [`RNSScreenStack.mm`](https://github.com/software-mansion/react-native-screens/blob/0017c1d5a4df209e49c7e5396042155008db4c74/ios/legacy/RNSScreenStack.mm#L748-L835)
  updates real navigation-controller stacks and pushes the incoming controller.
  It skips unattached windows and defers stack updates during an existing
  transition. In this implementation, React subview/Fabric mounting completion
  queues stack work after pending layout work (same file, `didUpdateReactSubviews`
  and `mountingTransactionDidMount`). That is not proof of final destination
  safe-area readiness before push.
- [`RNSScreen.mm`](https://github.com/software-mansion/react-native-screens/blob/0017c1d5a4df209e49c7e5396042155008db4c74/ios/legacy/RNSScreen.mm)
  publishes actual bounds to React layout state and calls this from
  `viewDidLayoutSubviews`; safe-area changes have their own notification.
  Destination geometry continues to be reconciled during UIKit layout.
- [`ScreenStackItem.tsx`](https://github.com/software-mansion/react-native-screens/blob/0017c1d5a4df209e49c7e5396042155008db4c74/src/legacy/components/ScreenStackItem.tsx)
  selects safe-area edges according to header/transition configuration, including
  iOS 26 handling. [`RNSSafeAreaViewShadowNode.cpp`](https://github.com/software-mansion/react-native-screens/blob/0017c1d5a4df209e49c7e5396042155008db4c74/common/cpp/react/renderer/components/rnscreens/RNSSafeAreaViewShadowNode.cpp)
  incorporates native inset state into selected Yoga layout margins. This is not
  evidence that all safe-area consumption can simply be removed from Dart.
- No equivalent generation/content-ready rollback gate for subsequent layout
  failure was found in this reviewed native-stack path. This is a scoped source
  finding, not a claim about every React error boundary or every stack variant.
  No React Native runtime fault/first-frame experiment was performed.

Neither precedent supplies the missing UIKit veto. Neither justifies importing
another layout system, masking failed content or declaring arbitrary layout
infallible.

#### 4. Existing owners and alternatives considered

Existing abstractions inspected:

- `NativelyPageNavigation.prepare:469` / `advancePreparation:569` start native
  navigation after chrome discovery; preparation is dispatched after the
  originating mutation commit.
- `NativelyRouteViewController.preparePageChrome:1216` currently publishes
  generation 1. `viewIsAppearing:1230` obtains real geometry, publishes generation
  2 and requests canonical work; `acceptsReady:1312` validates identity,
  generation and the actual environment; `contentReady:1342` attaches content.
- `RuntimeAdapter.flushPendingNow:104`, bootstrap's native frame receiver,
  `NativelyEngine.flush`, and `ProductionDirtyQueue` retain non-reentrancy and the
  single rebuild/layout/materialise/commit pipeline.
- Navigation `mounted_host.dart`, `transaction.dart` metrics validation and
  `transaction_commit.dart` readiness/BEGIN bind successful work to the active
  presentation and current generation.
- `rollbackPreparation:894`, `restorePreparationProjection:906` and
  `observePreparationRollback:946` request and observe restoration; they cannot
  retroactively prevent visibility. Settlement/acknowledgement owns cleanup.

Line numbers refer to the investigated working tree. A void frame callback is
not a success acknowledgement. Waiting for generation-2 readiness before the
present push would deadlock: readiness requires actual contained geometry, which
this path first obtains during appearance. Calling generation 1 authoritative
would hide the dependency, not solve it. The options do not approve provisional
geometry or a new provisional-content path.

| Option | Guarantee considered | Rollback / content-ready / generation checks | What is no longer guaranteed; feasibility |
| --- | --- | --- | --- |
| **A — native safe-area consumption** | For a designated automatic primary scroll, UIKit owns safe-area content adjustment; Dart does not duplicate that padding. A stronger “first Dart layout never needs final geometry” guarantee would require eliminating every dependency listed above. | Native consumption alone removes none of the three mechanisms safely: route bounds, application layout and commit can still fail. Removing readiness/rollback on this basis would require a separate, narrower public layout contract; identity/generation checks still protect actual environment updates. | The limited scroll guarantee already exists. Generalising it would change SafeArea/MediaQuery/Scaffold and application layout semantics and potentially structural-layout ownership. It is **not a sufficient general handshake option** under current promises; no such architecture change is recommended. |
| **B — error content, no layout-failure rollback** | Recoverable build/layout failure produces reported, valid error content for the destination; native navigation proceeds to that error page. This promise covers only failures for which an independently valid error subtree can actually be committed. | Remove rollback for those recoverable content failures; readiness describes normal/error content publication, not a veto of UIKit visibility. Keep current identity/generation validation and recovery/fault handling for native commit/host failures not covered by the error boundary. | Gives up leaving the previous page untouched on application layout failure and may expose an error page. It does **not** prove no empty frame while recovery content is prepared, nor recovery from arbitrary native/resource failures. Requires an approved error-content contract and implementation; Flutter's build handling alone does not establish a complete layout fallback. Not present today. |
| **C — accepted: readiness for successful commit, rollback as recovery only** | The exact owner-approved guarantee at the start of this amendment governs successful push reporting, logical stack commitment, failed preparation, observed restoration and fault reporting. | Keep content-ready as evidence for attachment/logical success; keep identity/generation/sample validation; keep existing rollback/restoration as recovery and acknowledgement as cleanup. Remove only the claim that these gates can veto visibility after UIKit has received the push. No extra scheduler or restoration mechanism. | Explicitly gives up “an unready/failed destination can never appear”, “the visible stack never changes on preparation failure”, and any maximum blank-frame/duration promise. UIKit may display the destination before recovery. Current state tests support recovery, **not** the missing visual guarantee. This is the smallest implementable contract correction using existing owners. |

**Decision: C accepted.** The owner explicitly accepts the lost failure-visibility
guarantees listed above. The evidence supports successful current-generation
publication and observed restoration, while the supported native lifecycle does
not support the stronger veto. Option B is a separate
[framework error-content roadmap item](../ROADMAP.md#separate-follow-up-framework-error-content),
not an additional accepted mechanism in this ADR. Ordinary examples succeeding is consistent with
this being a failure-policy question, rather than a defect in every successful
push. Real application/layout/commit failures make “injection only, ignore it” an
insufficient contract, but do not justify a new navigation mechanism.

Ownership analysis:

- Dart owns immutable widget configuration, application errors and structural
  layout under actual route constraints.
- Natively owns canonical publication, readiness correlation, logical success,
  recovery reporting and lifetime/cleanup through the existing transaction owner.
- UIKit owns actual containment, safe areas, navigation animation, visibility and
  transition completion once a push is requested.
- Platform requirement: actual insets come from the actual controller hierarchy;
  appearance notification is not a failure-safe admission veto.
- Existing ownership is insufficient **for the strict never-visible guarantee**,
  because Natively asks UIKit to transition to obtain geometry and then tries to
  retain visibility admission authority. C corrects that claimed authority.
- Reason a new abstraction is necessary: **none established** for C. B would need
  a separately approved error boundary; A's generalisation would need a separate
  public/architectural decision. Neither is silently included in C.

#### Verification follow-up and implementation boundary

- **Non-blocking for this architectural acceptance:** add an application-hosted,
  debug-only injected preparation failure in the notes example, with identifiable
  previous and failed pages; record it on iOS 27 and report how many captured
  frames show the failed page before recovery. Retain the capture cadence and
  recording limitations so callback timings cannot be mistaken for frame counts.
  This item remains outstanding; it does not reopen or block acceptance of C.

Future implementation verification must cover normal current-generation success,
actual application build/layout failure, failed measurement/commit, stale
readiness and flush refusal, and restoration reported only after the previous
retained native stack is observed restored (otherwise fault). Reuse valid
bar/no-bar, swipe and rollback evidence; do not repeat broad acceptance. A
failed-page frame is permitted under the accepted guarantee and must be reported
honestly, not hidden or relabelled as “never visible”.

This update records the architectural decision and the separate roadmap item only.
It does not authorize production/test changes or execute the debug-only follow-up.
No API/ABI, Android, modal/sheet, AppBar, or ADR-0024 no-chrome ownership change is
approved. No provisional/borrowed geometry, hidden presentation, custom animation,
offsets, timers, save/restore replay, or new synchronisation machinery is approved.

### Proposed amendment: settled transactions release the slot — 2026-11-17

**Status: Accepted** — the owner approved it and its implementation on 2026-11-17
("Approve, implement").

#### Problem and evidence

The owner reported on iPhone (iOS 27.2.1) that after two quick push/Back sequences
in `examples/counter/lib/icon_button.dart`, buttons highlighted on the revealed page
without firing callbacks, the `…` menu did not open, and scrolling continued.
The iOS 27.0 simulator reproduced the ignored actions. The owner's requirement
(2026-11-17) is to reflect each Back that UIKit accepts at the user's pace.

Trace (temporary prints, iOS 27.0 simulator): Dart push transaction 3 was accepted, began and
settled; UIKit then performed a Back pop and showed the previous page, but no native start event
reached Dart. Dart's committed stack still had the pushed page on top, and
`NavigationActivity.acceptsNativeAction` refused every action on the visible page
(`blocked onPressed`).

Cause, from source: stage 4 above makes the next presentation transaction wait for Dart's
settlement acknowledgement and the native release. Between UIKit settling a transaction and that
release, the iOS host still holds `active`. `navigationController(_:willShow:animated:)` reports
an accepted Back only when `active == nil`, so a Back inside that window is performed by UIKit
and never reported. The edge swipe is disabled during the window
(`setInteractiveBackEnabled(false)`) but UIKit's Back button cannot be, and Dart's `startNative`
also rejects a native start while `_active` is set.

#### Proposed decision

Settlement, not release, ends a transaction's ownership of the Navigator slot.

1. When native settlement is adopted (stage 3: committed, cancelled or failed with a proven
   projection), the transaction leaves the active slot on both sides. Its committed stack and
   revision are already final. The next transaction, native Back or queued Dart operation,
   may start immediately, based on the settled revision.
2. Release (stage 4) continues per transaction, matched by identity: Dart acknowledges, the host
   closes that transaction's exits and emits release proof, and Dart disposes exactly those exit
   entries once. Several settled transactions may await release at once; their exits are
   disjoint because each exit left the committed stack at its own settlement. A mutation
   batch may therefore carry several acknowledgements (one per transaction) next to at most
   one prepare, begin or retire per Navigator.
3. Native Back is always reported when UIKit or Android accepts it: the host no longer disables
   the interactive pop or ignores `willShow` because an earlier transaction awaits release.
   Platform limits still apply as the platform defines them (UIKit refuses Back while its own
   transition is in flight).
4. Unchanged: one transaction prepares or transitions at a time; preparation, readiness, begin,
   cancellation, rollback, fault and status-recovery rules; identity and epoch checks; no
   replay of Dart state over a native interaction. Retirement additionally waits for every
   pending release, not only the active slot.

#### Ownership analysis

- Dart owns: the committed stack and revision (adopted at settlement), route results and disposal
  of exit entries after release proof.
- Natively owns: transaction identities, settlement adoption, per-transaction release matching.
- Native platform owns: Back gestures and buttons, transitions, and when a pop happens.
- Platform requirement being satisfied: a Back accepted by UIKit or Android must be reflected
  in Natively's committed stack, however soon it follows the previous navigation.
- Why existing ownership is insufficient: the release window is a Natively-created interval with
  no platform counterpart; holding the slot through it drops platform-owned Backs.

Existing abstractions inspected: `NavigationTransactions` (`_active`, `startNative`,
`settleNative`, `released`, `_release`, retirement), `NavigationActivity` native-action
eligibility, iOS `NativelyPageNavigation` (`active`, `willShow`, `settlePageShow`, action-4
acknowledgement, `setInteractiveBackEnabled`, status recovery) and `NativelyNavigationTransaction`,
and the Android `NativelyPageNavigation`/`NativelyNavigationTransaction` counterparts. No new
abstraction: the active slot is split from a per-identity pending-release map on each side.

#### Required tests before acceptance

- Dart: a native start arriving after settlement and before release is accepted; exits of two
  overlapping releases are each disposed once; retirement waits for pending releases; existing
  queue, cancel, rollback and fault tests unchanged. Each new test fails before the change.
- iOS (27.0, 26.4) and Android (Pixel_9_Pro_Fold) native: Back accepted while an earlier
  transaction awaits release is reported; its release and the earlier one both complete.
- Device: the owner's push/Back sequence at full speed on the iPhone, buttons and menus respond
  afterwards; the Phase 14 core navigation smoke gate passes.

#### Addendum: the page a native transition reveals — 2026-11-17

**Status: Accepted** — the owner approved it on 2026-11-17: accept actions the native
platform delivers to the revealed page, and defer routed pushes until the active native
transition settles, preserving cancellation behaviour. The approval applies to this
addendum. Overall navigation and Chat acceptance remain separate, and the intermittent
scrollbar snap remains provisional.

The 17 November iOS 27.0 simulator reproduction in
`examples/counter/lib/icon_button.dart` logged `blocked onPressed` when UIKit
delivered an action to the revealed page. Dart still treated the sheet as its
committed top while waiting for `presentationControllerDidDismiss`.

The saved iOS simulator contact sheet shows the Counter sheet at several heights
and the Buttons destination after dismissal. An app log records a menu close.
The Android emulator screenshots show the Home actions page with and without
its sheet. These captures establish visible states at the sampled instants.
Exact tap delivery, including Android's dialog-window input ownership during
exit, would require input and lifecycle timestamps. The preceding addendum's
physical-device evidence concerns the earlier push/Back sequence.

Decision:

1. While a native transaction is active, the page it reveals (the last entry of its destination
   stack) accepts actions, as the page it is leaving already does. The platform routes input
   between them; Natively does not choose for it.
2. A routed push requested while a native transaction is active waits for that transaction and
   applies to the stack it settles, through the existing queue (`whenReadyForRouterIntent`, as
   `go` already does). Before, it was built over the leaving page and then refused as superseded
   or invalid. A repeated press during the same transition returns the same pending push.
   Imperative pushes already build their stack at their turn and are unchanged.
3. Unchanged: Dart-initiated transactions, cancellation (the revealed page stops accepting once
   the platform cancels), settlement, release and retirement rules.

The Dart regression in `router_mounted_test.dart` verifies that a delivered action
is accepted before settlement and that its deferred push commits afterwards. The
recorded pre-fix run failed at both steps. The regression passed in the 17 November
continuation.

#### Addendum: abandoned staged UIKit initial page — 2026-11-18

The scoped decision in [ADR-0027](0027-native-staging-and-publication-abi.md#failed-uikit-initial-page-supersession--2026-11-18)
applies when an explicit keyed same-slot replacement abandons a failed
preparation of a publication-staged UIKit navigator's only initial page.
Dart rejects the pending route before it requests supersession, with the
stack of the reported preparation error. Publication owns native disposal.
The route remains retained until successor OPEN confirms release at that slot
or a host reset releases the old session.

#### Failed live UIKit destination layout — 2026-11-18

The widget adapter correlates a thrown layout node with its nearest registered
presentation boundary on the actual layout path. Element ancestry and route
descriptions are diagnostic context. Failure to read them cannot skip
correlation or replace the original exception.

When that presentation owns an already failed live UIKit preparation,
ordinary frames can reconcile Dart changes but cannot rerun the same pending
layout or publish its projection while UIKit is restoring or releasing it.
The existing command-only rollback acknowledgement runs before that check.
After native release, reconciliation removes the retired subtree and the old
layout node no longer blocks a drain. Scoped visible-range preparation
continues to require confined work and cannot consume the blocked layout.
Unrelated layout failures, Android and publication-staged UIKit keep their
ordinary retry path with valid fresh input.

### Modal sheet configuration — owner approved 19 November 2026

The owner approved shared `.sheet(ios: ..., android: ...)` configuration on routed,
declarative and imperative native routes. This supersedes the earlier exclusion
of configurable detents, within the modal ownership boundary documented in the
[native sheet options task](../tasks/native_sheet_options_2026-11-19.md).

Omitted values leave native defaults untouched. Initial values are applied only
when the native presentation is created. Options are immutable for a retained
logical route lifetime: value-equal rebuilds retain identity, and changed sheet
options fail before native mutation. This narrower configuration lifecycle avoids
replaying initial selection or replacing a focused editor after unrelated updates.
Existing kind replacement and typed logical-route completion remain unchanged.

Canonical immutable platform values belong to natively_native_model; route API
admission belongs to natively_widgets; codecs belong to natively_ffi; native
creation mapping belongs to the existing platform sheet owners. The configured
wire form must be length-framed and explicitly versioned, rejected by older hosts
before applying any mutations. Unconfigured presentations retain kind-only bytes.
Native settlement must retain the complete configuration identity. No additional
interaction controller, custom rendering or layout ownership is approved.

Acceptance requires independent default/native-option evidence, validation of
contradictory inputs, both entry paths and typed results, adaptive/native interaction
checks and explicit runtime limitations. Approval of the ownership boundary is
not completion or production acceptance of the new surface.

### Settled opaque Android predecessors — owner approved 19 November 2026

AndroidX FragmentManager owns drawable page transitions and the inverse Back
operation. A real outgoing Fragment stays drawable while the incoming page is
postponed, while it has incomplete visual coverage, and while a native Back
gesture reveals it. A full-screen modal or Material sheet keeps its drawable
underlying presenter through the established presentation path.

After an ordinary opaque page fully covers its predecessor and AndroidX
completes the native effect, the settled predecessor is hidden. The retained
Fragment, view and Dart state stay in place. The same Fragment transaction
records the hide so AndroidX owns inverse show, cancellation, and preparation
rollback. Staged reconciliation records the same reversible visibility for
each ordinary opaque page edge once its candidate is laid out and published.
The existing route input policy continues to govern which presentation is
eligible while native effects draw both sides.

A container-only accessibility child filter cannot block actions against a
previously cached raw Android node. With native visibility, settled opaque
predecessor controls are absent from raw traversal, and Android rejects actions
on cached nodes. Standard importance and descendant focus policy still apply
during visible transitions. Tests distinguish a covered route's visible effect
from its settled accessibility state.

The host is pinned to AndroidX Fragment 1.9.1. Its standard open and close
effects fade or scale both participating Fragment views when hide/show is in
the operation. Natively uses the public Fragment animator hook to keep only the
predecessor visually stationary. Its duration comes from the companion stock
AndroidX animator resource. The foreground retains its native effect and
FragmentManager completes hide/show. Revalidate resource timing, cancellation,
and disabled animations when changing the Fragment version. The regression
checks real incoming coverage and AndroidX resume separately and must reject
plain hide with its premature outgoing fade.
[Matched evidence](../tasks/phase_15_navigation_bar_production.md#android-covered-route-comparison)

### Platform-owned sheet positions — approved in coordinating review

The two native sheet option types own their respective positions.
`NavigationPresentation.sheet(ios:, android:)` has no cross-platform stop list
or selection. Omission preserves prior configuration, defaults and bytes.
AndroidSheetOptions adds an immutable list of AndroidSheetStop values and
initialStop. Supplying that list with the Android low-level position fields
is an error. The older fields remain available when the list is omitted.

iOS reuses its detents and initialDetent. IOSSheetDetent.content can appear
alone or before large, using a measured custom detent on iOS 16+ and the
existing native-large fallback on iOS 15. Existing iOS detents retain their
validation and mapping. UIKit owns selection and any subsequent adaptation.
Android uses one to three resting positions of the stock Material behavior,
resolving heights in physical order, merging coincidences and applying opening
selection once. Existing route-local nested scroll enrollment applies only to
Android sheets with the new list independently of automatic content insets.

Content sizing reuses the finite route layout offer and the observed ordinary
Dart layout extent. An expanding child can fill that offer. Explicit sizes
set the viewport. Native hosts own drag, keyboard geometry, selection and
dismissal. Dart owns authored configuration, route results and child layout.

Keep the existing sheet wire envelope and length-framed creation identity.
Add the content tag to the iOS detent records and the stop list to the
Android mask. The superseded local shared suffix is not a released ABI.
An optional platform-option capability distinguishes older hosts before
preparation. An older active host rejects only the new option it cannot apply.
An unsupported field on the inactive platform is omitted from the native
projection on that older host; Dart retains complete authored identity. The
existing preparation and settlement identity checks use the same projection.
No gesture owner, transaction stage or layout traversal is added.

#### Content-only Android Scaffold and sheet surface — approved in coordinating review

An Android sheet whose only declared position is content uses the finite
native content offer for an outer Scaffold's measured body and bars. Ordinary
Scaffold constraints, explicit numeric and full heights, the combined
content/full contract and omitted sheet options keep their existing
size rules. A body that uses the bounded offer still reaches the maximum
available height. The route does not subtract Material's already consumed
padding; the existing viewport intersection supplies only remaining insets.

An opaque, untransformed rectangular decoration that covers the committed
route root supplies the sheet's outer surface. The Material shape can use
that same solid color in its own exposed edges, independently of the stop
declaration. Translucent or contained decorations leave the current themed
Material fill in place. Reuse the existing route pre-draw and native insets
dispatch, keeping Material's shape, overlap, status contrast, drag and
dismissal. Apply navigation icon contrast for a route surface only when the
sheet covers the bottom bar across the window. Android owns the bar, its
contrast enforcement and any system scrim. No bars or surface paint are
placed over the presenter, and there is no new wire field.

The existing content/full path uses one frame both to report content extent
and to place its Dart subtree. A short fit and re-expansion of that same
Scaffold into a full-height Dart viewport would require separate measurements
or a separate measured-extent protocol. That change remains outside this
correction; use a shrink-wrapped body without Scaffold or separate explicit
positions when a short-to-full span is needed now.

#### Content-only iOS Scaffold — approved in coordinating review

A sheet with a sole `IOSSheetDetent.content` fits an outer Scaffold's
measured AppBar and body under the existing finite loose-height offer when
the iOS host advertises platform sheet options version 2 or later. An
expanding body can still fill the offer. UIKit uses the committed root
frame to resolve the custom detent and owns its resizing and dismissal.

The fitted Scaffold reuses the ordinary iOS AppBar placement. With
`extendBodyBehindAppBar: false`, a body without a designated automatic scroll
starts below the UIKit top safe inset, which its descendant media consumes
once. An explicit request to extend behind the AppBar retains raw placement. UIKit's
designated primary scroll and supported direct multiline editor continue
to use automatic content inset adjustment. The existing viewport, measured
root and wire options carry the complete contract.

Omitted, fixed, system, and combined content/large detents retain their sheet
sizing. On iOS 15 the version-1 host uses native large and ordinary sheet
Scaffold sizing. See [native verification](../tasks/ios_content_scaffold_2026-11-28.md).

#### Android sheet content follows the Material shape

Clip the Android route's drawn descendants to the current native Material
sheet shape. The shape includes Material's corner interpolation during drag
and settlement. Use the existing native route viewport and pre-draw path to
map the shape into its content coordinates, including Material's padding
and native transforms. Refresh the clip only when the geometry changes.
This applies to implicit and explicit stops. A native sheet background
without a Material shape keeps its existing rectangular presentation.

Material retains the panel background, position, gestures, insets,
elevation, motion and dismissal. The clip neither measures the Dart subtree
again nor draws over the presenter, system bars or stock drag handle.
There is no new wire field, Dart paint contract or iOS behavior.

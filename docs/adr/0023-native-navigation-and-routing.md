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
Unknown or malformed locations yield deterministic routing errors and leave the
committed configuration intact.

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
- actual measured metrics precede ordinary layout, attachment and the first visible frame,
  with no empty first frame or guessed container size;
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

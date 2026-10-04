# ADR-0025: Scoped Navigator retirement

- **Status**: accepted by explicit project-owner approval on 2026-10-02
- **Date**: 2026-10-02
- **Phase**: 14B
- **Successor to**: [ADR-0023](0023-native-navigation-and-routing.md) for removal of a mounted Navigator scope only
- **Preserves**: [ADR-0024](0024-ios-no-chrome-interactive-page-pop.md) and Phase 14A native interaction ownership

## Context and verified gap

When a mounted `Navigator` leaves the Dart element tree, its mounted host clears
its content without retiring the registered native Navigator container. The normal
native mutation validators reject deletion/detachment of a registered container
and its ancestry. ADR-0023's `released` event is transaction-scoped: it proves
release of outgoing presentations from one settled route transaction, not release
of every presentation and the container owned by a disappearing Navigator. A
session reset would incorrectly remove sibling Navigators.

The current Android adapter uses the Activity's shared `supportFragmentManager`
for every Navigator. Its reset-only `close()` can remove its back-stack suffix
only if every entry above its first entry belongs to that adapter. Therefore an
explicit retirement command alone cannot safely retire an arbitrary sibling
whose entries are interleaved with another sibling's. Scope-local FragmentManager
ownership is part of this decision, subject to the focused platform checks below.

Existing abstractions inspected:

- `NavigatorState`, `NavigationMountedHost`, `NavigationTransactions`, route
  results and `NavigationActivity` in `natively_widgets`;
- the one native node registry, native snapshot/differ, canonical mutation/commit
  path and session reset;
- the iOS contained `NativelyPageNavigation` and Android Fragment/Material page,
  modal and sheet adapters; and
- ABI 4 navigation identities, `released`, `fault` and `queryStatus` events.

Reason a new abstraction is necessary:

- None of these owners records the interval between logical removal of one
  Navigator and release of **all** of its native presentations and container.
  Extend the existing mounted-owner/session record with a narrowly scoped
  retirement lease and extend the existing navigation protocol. Do not create a
  second router, renderer, native registry or application root.

Ownership analysis:

- **Dart owns** the committed route configuration, public Navigator membership,
  route lifetimes/results and the decision that a scope has left the element tree.
- **Natively owns** correlation, the temporary retirement lease, event validation,
  retained content projection and release-before-disposal ordering.
- **UIKit/Android own** live presentation, transitions, gesture terminal states,
  native containment and final native release. Material owns sheet motion and
  terminal `STATE_HIDDEN`; the native host retains only ADR-0023's approved scrim,
  outside target and single back callback roles.

Platform requirement being satisfied: UIKit containment/presentation and
FragmentManager/Material ownership can outlive a Dart parent reconciliation;
their resources and interactions must reach a safe native terminal point before
Natively removes the native owner. The Android shared back stack also forbids
selective suffix popping when another owner has entries above it.

Why existing ownership is insufficient: route transaction release does not
identify the entire Navigator owner or prove that its native container can be
deleted. The current mounted host stops receiving events when its Element unmounts.

## Decision

### Scope identity and authority

One mounted Navigator lifetime is identified by the existing pair
`(sessionEpoch, navigatorNodeId)`. The node ID is allocated monotonically by the
single native root and is already carried by every navigation command/event;
route-lifetime and presentation IDs are correlated with that owner in the
transaction record and native adapter. Rebuilding compatible State retains the
same node ID. Removing and recreating the Navigator allocates a new node ID;
hot restart allocates a new epoch. No additional Navigator identifier is needed.
Never infer ownership from a logical key, tree location or presentation ID alone.

Dart's parent reconciliation removes the Navigator from its **current committed
widget tree** at once. This is not a route pop or a new committed route revision.
Its old native projection remains leased until release. The removed Navigator is
absent from `Navigator.of(context)` lookup, route queries and application routing
immediately; no native host becomes a second logical router during the interval.

The internal lifetime needs only `active`, `retiring`, `nativeReleased` and
`disposed`. `nativeReleased` may be represented by the terminal event/lease
removal rather than a persistent state object. Retirement is an internal effect
of actual Element removal, not a public `Navigator.retire()` API. Ordinary
compatible rebuild/hot reload never triggers it.

At the transition to `retiring`, reject new application push/replace/remove
requests with the existing navigation-operation error type; a held `NavigatorState`
or `Route` cannot renew ownership. A void `pop` uses its existing unmounted
`StateError` contract rather than silently enqueueing work. Calls through an old
`BuildContext` follow normal unmounted-context behavior. No new native
presentation is admitted for that scope. Disable old route tap/actions through
the existing activity gate and stop route focus/autofill eligibility, while
preserving the platform's active input/gesture ownership until its terminal
outcome. Other Navigators remain fully active.

The retirement lease holds only `(epoch, navigatorNodeId)`, retirement request
identity, committed revision, active transaction identity if any, exact owned
route-lifetime/presentation/root IDs, pending result/disposal records, native
event sink and retained native-owned route-content branch. It does **not** keep
the removed parent subtree, inherited Navigator lookup or unrelated siblings
alive. Existing node registry, materializer, snapshot/differ and mutation path
continue projecting that retained branch; there is no second traversal or
renderer. Its only purpose is to keep native-referenced roots, route State and
editors valid until native release. Once no native owner references them, remove
the branch through the ordinary diff and dispose exactly once. This lease is
needed because ADR-0023 expressly requires removed route content to remain
mounted while native presentation still references it.

### Terminal ordering and results

1. Parent reconciliation marks this scope retiring, removes its inherited lookup
   and action eligibility, freezes new work, and retains the native-owned content
   lease. Pending queued operations that never entered native preparation fail
   with a navigation-operation error. An accepted staged insertion must first
   reach its existing rollback/release or terminal settlement path.
2. Send one scoped retirement request after any accepted native interaction has
   reached a terminal commit/cancel outcome and its existing transaction has been
   acknowledged/released. The request may be recorded while that work drains; it
   must not pre-empt its platform owner. No synthetic public pop or Dart gesture
   progress is generated.
3. Native retires the remaining presentations owned by this Navigator, observes
   their terminal release and removes this adapter/container registration. Its
   final scope event certifies that no page, modal, sheet, active transaction,
   back callback or native reference to an owned content root remains.
4. Dart validates the terminal event against the lease's exact owner/request and
   release set. It completes each still-pending **committed** route result once
   with `null`, matching ADR-0023's logical removal result; no fabricated user
   result is supplied. It removes retained route content, invokes each
   `Route.dispose()` once **after** native release, and drops the lease. A route
   that already settled keeps its result. A push that never committed completes
   with its operation failure, not `null`. No old result is delivered into a
   restarted session.

The logical absence therefore precedes native release, while ordinary successful
retirement result settlement and Dart route/content disposal follow native
release. This is intentional: logical absence stops new routing immediately;
native release is the proof needed to finish old lifetimes safely. A retirement
fault reports an error rather than pretending a successful `null` removal, and
retains native-owned content until reset or proven recovery. The existing
navigation fault rules apply to any accepted transaction that cannot prove its
projection. Route results must neither complete twice nor wait silently after a
reported terminal fault: unresolved result futures receive the same scoped
navigation failure once; physical content remains leased pending safe release.

### Active native interactions and overlays

Retirement does not drive or cancel a platform-owned interaction merely because
Dart removed its parent. On iOS, an accepted UIKit edge/content interactive pop
continues under its existing transition coordinator/delegate. On Android, an
accepted FragmentManager predictive page back continues through its documented
start/progress/cancel/commit and final back-stack callbacks. Its current temporary
back guard keeps the ADR-0023 interaction-lifetime rule; it is not a retirement
driver. In either platform, a commit settles once through the existing native
transaction and a cancellation changes no route result, stack or editing state.
Retirement then drains whichever native projection is terminal. A programmatic
push/pop already begun also reaches its normal terminal settlement or proven
rollback before the owner is retired. No per-frame Dart arbitration occurs.

For a UIKit modal, wait for dismissal completion and any active interactive
dismissal to resolve before removing its presenter. For an Android full-screen
modal, wait for FragmentManager's terminal lifecycle/removal. For an Android
Material sheet, an outside/drag/accessibility/back dismissal still converges on
Material `STATE_HIDDEN`; retirement requests `STATE_HIDDEN` for a sheet not
already hiding and waits for the same terminal path. A sheet already in an
interactive predictive gesture resolves that gesture first, then retires its
terminal projection. The native host never implements sheet movement or
predictive visuals. UIKit sheet dismissal similarly resolves through
`UISheetPresentationController`/UIKit before presenter containment is removed.
The one Navigator-lifetime request covers pages, overlays and covered routes.

If the platform destroys the host during a pending interaction, the existing
session reset/teardown path supersedes scoped retirement. If a host remains
alive but cannot observe or prove a terminal state, it emits a fault and retains
the lease; it must not force-delete or guess success.

### Native containment and multi-scope isolation

iOS releases only the matching contained navigation controller and its owned
presented chain, after its active transition is terminal. Its own
`removeFromParent()` containment cleanup and dismissal completion are the native
release boundary. A sibling controller and its focus/input ownership are not
touched.

Android must first place each Navigator's page/modal back stack under a
scope-owned parent Fragment and **its child FragmentManager** (or an equivalently
public, demonstrably isolated FragmentManager owner). The existing shared
Activity `supportFragmentManager` may still host those scope-owner Fragments,
but must not hold interleaved route entries from separate Navigators. The owner
Fragment is native containment, not a second logical router or renderer. The
host MUST derive the scope-owner Fragment selected as AndroidX's primary
navigation Fragment from Natively's existing committed Navigator/presentation
ownership. It MUST NOT infer that selection from transient focus, native view
visibility, Fragment ordering, the most recent event emitter or another
native-side heuristic. Selecting the primary navigation Fragment delegates
AndroidX back handling to the container corresponding to the already-authoritative
Dart/Natively ownership; it does not make FragmentManager an independent
navigation-policy authority or create a second back callback or visual driver.
The child manager keeps FragmentManager responsible for accepted page
transitions and predictive visuals; Material retains the approved sheet boundary.
Retiring A cannot pop or
remove B's entries. Focused production integration evidence MUST prove that
scope-local child FragmentManager containment preserves Android system back,
predictive-back start, progress, cancellation and commit, terminal callback
ordering, and sibling Navigator isolation before Android retirement is
considered implemented. If that evidence fails, implementation MUST stop for
another architecture decision rather than use `commitAllowingStateLoss`,
session-wide reset, shared-stack suffix popping, custom predictive animation
or another logical back stack.

If a child Navigator is removed alone, retire only the child; its parent remains
active. When a parent subtree containing descendant Navigators disappears,
mark each descendant retiring with its own identity and release descendants
before native ancestors that contain them. A parent lease stays until its
descendant leases complete; unrelated siblings proceed independently. These
dependencies are discovered from existing Element/native containment, not by a
new logical stack. A newly mounted Navigator at the same tree location is a
different lifetime and may operate while the old lease drains, provided native
containers do not collide.

### ABI extension, idempotency and failure

Extend ABI 4 `NAVIGATION` conceptually with action `retireNavigator` and event
`navigatorReleased`. Their final numeric tags and exact byte layout must be
specified in `docs/FFI_ABI.md` before implementation; this ADR does not amend
the ABI.

The ABI v4 tag extension requires an explicit bootstrap capability check for a
new Dart runtime paired with an older v4 host. The host exports
`natively_<platform>_supports_scoped_retirement() == 1`; Dart rejects a missing
or false capability before reset or mutation. The v4 wire framing and existing
tag encodings remain unchanged. An older Dart runtime does not send the new
action, so a newer host does not emit the new event to it.

Reuse the existing 32-byte identity
`(epoch, navigatorNodeId, transactionId, baseCommittedRevision)` with a fresh
Dart-origin odd transaction ID. The command has no route-stack or gesture body.
The retirement request uses the existing `transactionId` namespace **only** for
request identity, correlation, idempotency, status recovery and terminal-evidence
replay. It is a lifecycle-retirement request, **not** a route transaction: it
does not represent push, pop, replace or remove, does not create or advance a
committed route revision, and MUST NOT participate in normal route-operation
semantics except where the existing shared request/status/replay infrastructure
is deliberately reused.
The native adapter accepts it against the exact owner and revision, records it
once, waits for the active transaction's terminal release, and then drains the
remaining presentations. No normal route revision is fabricated by retirement.

The terminal event carries that same identity and the unique presentation IDs
released by the scope request. Existing transaction-scoped `released` events
remain authoritative for presentations released by an in-flight transaction;
the final set must match exactly the still-owned presentations in the retirement
lease. The final event additionally certifies deregistration and zero native
references to the container/content roots. It is the proof that permits ordinary
container deletion. These fields are release evidence, not a full route stack.
No separate per-page/modal/sheet retirement opcode or duplicate per-route
release protocol is added.

An exact duplicate request is idempotent while pending; after completion it
replays cached terminal evidence. A conflicting request identity or mismatched
owner/revision is rejected before native work. The existing explicit
`queryStatus` mechanism can return the retirement phase or replay cached
terminal/fault evidence after a lost event; it is not polling. Duplicate
completion, old epoch, wrong Navigator ID, wrong request ID or wrong release set
cannot dispose routes or complete results again. A late route/action/focus,
modal/sheet/back or transition callback is correlated with the old owner and
rejected after terminal release; during draining only the lease's native event
sink may observe terminal callbacks. A new Navigator never inherits them.

If Android `FragmentManager.isStateSaved` or another documented lifecycle
boundary prevents safe removal, retain the request/lease and defer release until
the manager can legally perform it; do not allow state loss. A stale pre-admission
request is an ordinary rejected command. An accepted request that cannot prove
release emits an explicit fault, preserves resources and requires the existing
reset/recovery path. Normal duplicate/already-retired delivery is not a fault.
Session reset invalidates pending retirement identities, releases the entire
native host before Dart disposal, and does not require individual final scope
events. Hot restart and application shutdown keep that existing whole-session
path; ordinary subtree removal never invokes it.

Retirement is local: no sibling rebuild, full route replay, root recreation,
global reset, synchronous polling or per-frame Dart/native traffic.

## Platform evidence and implementation gates

UIKit's public [transition coordinator](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinator)
and [cancellation context](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinatorcontext/iscancelled?language=objc)
provide the supported terminal transition boundary. UIKit documents
[dismissal completion](https://developer.apple.com/documentation/uikit/uiviewcontroller/dismiss%28animated%3Acompletion%3A%29)
and [parent containment removal](https://developer.apple.com/documentation/uikit/uiviewcontroller/removefromparent%28%29).
These APIs support waiting for terminal interaction/dismissal before containment
cleanup; they do not justify removing an owner mid-gesture.

AndroidX documents [FragmentManager back-stack callbacks](https://developer.android.com/reference/androidx/fragment/app/FragmentManager.OnBackStackChangedListener)
for predictive start/progress/cancel/commit and final state, and public
[child FragmentManagers](https://developer.android.com/reference/androidx/fragment/app/Fragment)
with [primary-navigation delegation](https://developer.android.com/reference/androidx/fragment/app/FragmentTransaction#setPrimaryNavigationFragment(androidx.fragment.app.Fragment)).
The [predictive-back guide](https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture)
also describes child FragmentManager callback priority.
Its [FragmentManager guide](https://developer.android.com/guide/fragments/fragmentmanager)
explains that `saveBackStack` removes a named entry and all entries above it;
that is not a safe selective-retirement mechanism for today's interleaved
sibling entries. [FragmentManager](https://developer.android.com/reference/androidx/fragment/app/FragmentManager)
also exposes `isStateSaved`. Public
[Material `BottomSheetBehavior`](https://developer.android.com/reference/com/google/android/material/bottomsheet/BottomSheetBehavior)
remains the sheet terminal owner under ADR-0023.

No new empirical probe or additional mature-framework survey is required to
propose this ownership decision: the repository's actual shared-manager code and
these public contracts identify the necessary boundary. Acceptance of this ADR
does **not** prove the nested-manager predictive behavior. The narrow
production integration tests below must establish it before calling the
retirement capability implemented; failure reopens only that precise platform
question, not the entire navigation architecture.

## Tests required before Phase 14B can proceed

- Dart: remove one Navigator; assert immediate lookup/action ineligibility,
  terminal null results for committed routes, error for never-committed pushes,
  release-before-State/Route disposal, exact once, and no retained unrelated
  subtree. Cover duplicate/lost/retried completion and accepted fault.
- Multi-scope: retire sibling A while B pushes, pops, keeps results, focus and
  native resources; retire a nested child while parent operates; remove a
  parent with children and prove descendant-first release; recreate a Navigator
  at the same location before the old completion.
- iOS: real adapter retirement during page push/pop, held interactive pop
  cancel/commit, modal and sheet dismissal; verify native terminal callback
  ordering, no dead-route callback, correct containment cleanup and no sibling
  disruption.
- Android: first verify scope-owned child FragmentManager back dispatch and
  predictive visuals/cancel/commit; then retire during page push/pop/predictive
  interaction, full-screen modal, Material sheet drag/outside/accessibility/
  predictive dismissal, `isStateSaved` deferral and host destruction. Existing
  accepted page-back guard and Material ownership must remain unchanged.
- Runtime: one-root materialization, ordinary `natively run` subtree removal,
  route result/disposal behavior, hot reload of retained State, hot restart/reset,
  stale old-epoch events, replacement and sibling isolation on both platforms.
  Preserve Phase 14A negative controls and its already accepted evidence.

The checks must distinguish actual native terminal evidence from synthetic
mocked events. No public Flutter-like API is added by this decision; the
existing pinned Flutter 3.47.2 Navigator audit and supported-surface status
remain unchanged until implementation and conformance pass.

## Consequences and alternatives considered

- **Scoped explicit retirement (chosen):** aligns logical owner removal with
  native terminal release, uses current identity and one request/final proof.
  It adds a short-lived lease and requires Android native scope isolation.
- **Immediate Dart-only disposal:** rejected; native presentations can still
  reference route roots, editors and callbacks, and container deletion is
  currently rejected.
- **Session-wide reset:** rejected for subtree removal; destroys siblings and
  their route results/editing state. Retained for restart/shutdown.
- **Looping public `pop`/`remove`:** rejected; synthesizes navigation,
  violates a nonempty page topology and exposes intermediate committed states.
- **Native implicit detection of missing Dart owner:** rejected; native has no
  authority to infer Dart logical removal from absent snapshots and no terminal
  acknowledgement to gate Dart disposal.
- **Use existing per-transaction `released` alone:** rejected; it cannot prove
  release of the entire container or untouched committed presentations.
- **Shared Android FragmentManager plus `saveBackStack`/suffix pop:** rejected;
  public semantics remove all higher entries, potentially belonging to B.

This decision changes only the scoped lifetime edge of ADR-0023. Normal route
transactions, results, reset, native interaction ownership, Phase 14A visual
behavior and public Navigator API keep their existing contracts. Phase 14B
remains in progress; scoped retirement remains unimplemented until its focused
integration evidence and required tests pass. Phase 14C is outside scope.

## Reversal conditions

Reconsider this decision if public UIKit/AndroidX/Material APIs or focused
production integration evidence show that a scope cannot retain and release its
native owner without taking over platform interactions; if child FragmentManager
back dispatch cannot preserve accepted Android predictive behavior; or if the
existing root/materializer cannot retain only native-referenced content while
preserving release-before-disposal. Do not silently broaden native ownership or
weaken sibling isolation to work around such evidence.

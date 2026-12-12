# Abandoning failed navigation preparation

**Status** · The coordinating reviewer approved the scoped UIKit amendment in
[ADR-0027](../../adr/0027-native-staging-and-publication-abi.md). Android remains
an ownership assessment. Corrected-input recovery uses the existing
preparation on both platforms.

## Shared invariants

An ordinary Android preparation and a publication-staged UIKit preparation
both withhold readiness after a failed application build. A repeated metric
generation or an empty frame does not retry that attempt. A newer measurement
can rebuild the corrected destination, acknowledge current content, and permit
the same route transaction to settle. UIKit staging also waits for current
DRAWABLE and PUBLISHED proof before its Navigator can begin.

Existing owners inspected include NavigationMountedHost, NavigationTransactions,
NavigationTransactionCommit, NativeControlRoot's publication admission and
native-branch lease, the ordinary engine failure barrier, UIKit's publication
stage and page-navigation owners, and Android's Fragment preparation,
back-stack observation, scoped retirement, and session teardown.

Dart owns the request, correctable configuration, and the result Future.
Natively owns failure correlation, publication admission and render
eligibility, and retains route resources until the applicable release proof.
UIKit and FragmentManager own controller/fragment attachment, appearance,
transition and detachment. A diagnostic, a rejected Future and a publication
terminal are three different facts.

## UIKit publication supersession

The bounded test replaces the keyed Navigator at the same stable native slot
after its initial staged page fails to build. Before the change, deactivation
checks the published snapshot, misclassifies the already accepted staged
Navigator as ownerless, and throws
`A native-owned Navigator cannot retire locally.` The normal supersession
code never reaches the existing ABORT.

ABORTED/SUPERSEDED revokes authority for the exact stage. It is neither a
navigation settlement nor physical release. On UIKit,
`releaseTerminatedPublicationStage` can emit that terminal status while
release is deferred. Its generic removal check treats any active Navigator
as blocking, including the accepted unpublished first page that can never
begin once its publication is revoked. Android's publication owner can also
defer release when FragmentManager saved state.

The approved amendment covers an explicit keyed successor at the
same publication boundary with one accepted **initial page**, an original
build or layout failure, no BEGIN accepted or observed, no committed or
releasing routes, no subordinate publication, and all affected Navigator and
presentation nodes owned by that exact staged candidate. Preserve these
ownership conditions at the Dart admission and native release checks. Other
Navigator scopes keep their existing retirement rules.

- Establish failure when the Dart Navigator abandons its request. Use the
  existing rejected navigation result with the saved original stack and
  mark the consequence as already reported. The framework observer already
  received the original exception and stack. Abandonment does not report
  normal cancellation, commit, or rollback of a visible route. Publication
  notification never completes a route result.
- The enclosing publication owns the existing supersession ABORT and
  keeps the failed candidate's necessary Dart resources until native
  release. The removed logical branch leaves dirty-queue and ordinary
  materialization eligibility. Its staged IDs never enter the normal
  retirement snapshot. The engine's unrelated failed-build barrier stays
  in force. An unmounted or stale candidate cannot emit content-ready or
  BEGIN. No timer or general commit bypass is introduced.
- Permit the existing UIKit terminal stage disposal only for the matching
  unpublished first-page owner when it has no accepted transition, presented
  controller, interactive gesture, first responder or transition coordinator.
  The platform owner closes the staged controller and presentation roots
  through its existing stage disposal. Existing guards for real interactions
  still decide when release is safe.
- An exact ABORTED/SUPERSEDED event lets the owner offer a successor OPEN.
  It does not yet dispose retained route resources. For the single supported
  publication boundary, successful admission of that distinct OPEN is
  positive evidence that the previous stage has released. Both host OPEN
  paths reject the new request while release is pending at that boundary.
  A successful host reset is also release proof. This deliberately excludes
  subordinate publications whose release is not covered by the same guard.
- If ABORT is rejected, retain the same command, old baseline and resource
  lease. Reject or ignore stale request/revision/epoch and duplicate terminal
  evidence through existing checks. If opening the successor fails, keep the
  release obligation until a later valid OPEN or reset. If the already opened
  successor later fails, the old publication baseline stays visible and the
  successor must independently recover or be superseded.

Required evidence includes a production two-phase test with injected ABORT
rejection, replay of stale/duplicate evidence, release after successor OPEN,
observable rejection of the abandoned result, a healthy successor settlement
and replacement failure/reset. The UIKit native test must show no visible
transition, no attachment of the rejected content, and terminal stage release
before successor OPEN. Generic `blocksPublicationRemoval` should still
protect all current and interactive UIKit owners.

## Live Android preparation

The bounded Dart test leaves a failed push in its accepted pre-begin state,
submits a second push, and verifies that neither can publish or retire in
place. The old page stays current in the transaction projection. A user
initiated session reset ends the old scope and supports a fresh successful
navigation. A new push is not an existing public cancellation request.

The production host's PREPARE may already enqueue a Fragment addition, cover
the old page and append a named back-stack entry. For a suffix replacement
it may add staged Fragments and for a sheet it may add a separately owned
dialog. No Dart readiness or BEGIN commits. A system Back that starts before
BEGIN invokes the host's navigation-fault path. The normal settlement observer
requires phase 1. QUERY only reports or replays evidence. RETIRE requires an
empty active slot and no unreleased transactions, and it removes the entire
Navigator. Publication ABORT applies to a staged publication, not an ordinary
live Navigator. None of these routes establishes restoration of an individual
accepted preparation.

FragmentManager supplies reversible back-stack and fragment operations while
its state is writable. It does not supply a generic cancellation that selects
exactly Natively's provisional ownership across additions, page replacements,
and sheets. Asynchronous commits may already be enqueued and saved-state
sessions cannot use ordinary pop/commit to change that state. [FragmentManager API](https://developer.android.com/reference/androidx/fragment/app/FragmentManager) · [FragmentTransaction API](https://developer.android.com/reference/androidx/fragment/app/FragmentTransaction)

For an eventual **explicit abandonment of a live prepared page push**, the
minimum credible host slice is one accepted non-begun Dart page addition with
a named tail entry in a writable FragmentManager. Its platform owner would
reverse only the matching addition, then observe detached incoming content
and a restored prior page/owned stack before emitting existing rolled-back
settlement. The existing acknowledgement and release proof would follow.
The request and the pre-begin restoration observation are missing in the
current live protocol. Reusing scoped RETIRE to keep the current page would
change its contract. A Dart-only failure acknowledgement would fabricate
what the host has not restored. Do not infer this capability for sheets,
suffix replacements, saved FragmentManager state or user-owned Back.

A separate decision is needed to choose the caller's explicit cancellation
authority and a host request. A local Robolectric probe used the production
host to accept a named tail addition with readiness withheld. QUERY reported
phase 0 and RETIRE was rejected. A direct FragmentManager pop of the named
entry restored the same prior Fragment to `RESUMED` with its existing
content parent and detached the incoming Fragment's view. Natively emitted
only FAULT and continued to own both roots. This shows physical reversal for
one diagnostic case and leaves live Natively abandonment open. Normal
explicit session reset remains the bounded recovery for a persistent failure.

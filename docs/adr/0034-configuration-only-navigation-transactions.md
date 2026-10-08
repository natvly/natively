# ADR-0034: Configuration-only navigation transactions

- **Status:** Accepted — project-owner architecture and ABI approval, 2026-10-08
- **Date:** 2026-10-08
- **Amends:** [ADR-0023](0023-native-navigation-and-routing.md) and the [navigation ABI](../FFI_ABI.md#phase-14-navigation-extension-abi-v4), only for a preparation with zero presentation edits
- **Preserves:** [ADR-0030](0030-router-location-and-driver-contract.md) query-only route identity and [ADR-0032](0032-native-uri-ingress-and-deep-link-delivery.md) warm-link ordering

## Context

A warm `go` from `/store/42?category=phones` to
`/store/42?category=laptops` changes the immutable route configuration but
retains its route lifetime, Element/State and native presenter. The existing
Navigator reconciliation correctly stages that configuration and computes no
presentation edits. The wire encoder rejects `prepare(editCount=0)`, as do both
native decoders. The native presenters also assume that `begin` starts a push,
pop or replacement; neither can settle an unchanged projection today.

Inventing a replacement would violate retained native identity. Publishing the
new configuration locally in Dart would bypass the accepted native transaction,
revision and settlement boundary. The actual question is whether the existing
transaction can validate and commit an unchanged native projection.

Existing abstractions inspected:

- `RouterDriver`, `RouterIntent`, `RouterConfiguration`, Navigator's generation,
  committed stack and `NavigationTransactions` queue/transaction;
- `NativeNavigationCommand.prepare`, the Dart wire encoder, iOS/Android decoders
  and host shadow projection validators;
- iOS `NativelyPageNavigation`/`NativelyNavigationTransaction` and Android
  `NativelyPageNavigation`/`NativelyNavigationTransaction`, including status,
  acknowledgement and retirement.

Reason a new abstraction is necessary: **none**. The proposed branch belongs to
the existing transaction and host presenter owners. No new route model,
settlement owner, opcode or navigation queue is proposed.

Ownership analysis:

- **Dart/RouterDriver owns:** URI interpretation, guards and immutable desired
  route configuration.
- **Navigator owns:** route lifetime, transaction ordering, committed logical
  configuration and publication only after validated native settlement.
- **Native host owns:** presentation projection, native revision, exact accepted
  identity, terminal evidence and release of the transaction slot.
- **UIKit/Android own:** actual transitions and interactive presentation; a
  zero-edit transaction starts no platform transition.

Platform requirement being satisfied: no UIKit or Android presentation operation
is required for unchanged native identity. The requirement comes from the
accepted public `go` semantics and the existing cross-boundary revision contract.
Existing ownership is insufficient because its admission rule and presenters
assume at least one presentation edit.

## Decision

**Choose Option A:** admit `editCount=0` in the existing action 1 `prepare` for
an already committed, nonempty Navigator projection. The wire layout, action
tags, event tags and transaction identity stay unchanged. The host projects the
empty edit list against its captured committed stack and revision, checks the
same epoch, owner, odd transaction ID, active-slot exclusion, root ownership and
page/overlay topology, and requires the projected descriptors to be exactly the
committed descriptors. No zero-edit preparation may activate an empty Navigator.
An identical Router configuration remains the existing local no-op and does not
allocate a transaction; zero edits are admitted only when Dart has a changed
logical configuration to publish.

The normal accepted preparation reserves the host's single transaction slot.
There are no incoming presentations, so no new route metrics or `contentReady`
events are required. After ordinary retained-content mutations, if any, pass
through the canonical batch, Dart sends the existing action 3 `begin`. Each
native presenter takes an explicit **zero-edit branch**: it emits `began`, then
atomically settles the unchanged descriptor projection as `committed`, advances
the native revision from base to base+1, and emits the existing `settled` event.
It does not call UIKit navigation/presentation methods or FragmentManager, wait
for an animation callback, change the native route map, or fabricate gesture or
content-readiness evidence. Dart validates that terminal projection and revision
before publishing the staged configuration and calls the existing action 4
settlement acknowledgement. The host emits `released` with an empty list and
frees the same transaction slot. Retained presentation, controller/fragment,
root and lifetime identities remain exact.

Before `begin`, an accepted preparation that cannot proceed uses the existing
verified rollback/fault path at base revision. A valid zero-edit `begin` has no
asynchronous platform transition to cancel: after acceptance its `began` and
committed `settled` evidence are produced in the same host turn. Native Back,
sheet dismissal and retirement cannot interleave while the slot is active.
A later failure of the retained-content mutation batch prevents `begin` and
must not publish the Dart configuration. Native reset invalidates the old epoch
as before; hot reload retains the owner and hot restart resets it.

Exact duplicate `prepare` and acknowledgement commands remain idempotent;
conflicting reuse and stale revision/epoch are rejected. The host retains
terminal identity/evidence through acknowledgement as for ordinary navigation.
An explicit `queryStatus` reports preparing, begun, settled or released and
replays cached terminal settlement/release proof when available. Status alone
never authorizes Dart publication.

### ABI compatibility

The current mutation protocol is ABI v5 and carries the navigation extension
introduced in ABI v4. Accepting count zero broadens the meaning of an existing
record without changing its bytes. Older matched-version native decoders reject
it, so the version number alone cannot establish support. Add a symmetric
`uint32_t natively_<platform>_supports_zero_edit_navigation(void)` capability,
returning 1, and require it during new Dart bootstrap after the ABI version
check and before host reset or any mutation. A missing symbol or other value
fails clearly. This follows the scoped-retirement capability precedent. Older
Dart continues to use a newer host because all nonzero-edit records retain their
contract. No ABI v6 or new opcode is justified for this additive admission. The
project owner approved the new C symbol and count-zero semantics on 2026-10-08.

Option B, a separate configuration-only action, would duplicate identity,
status, settlement and acknowledgement paths without an additional platform
requirement. A local Dart commit or fake replacement would break the accepted
ownership or identity guarantees.

## Required verification

- Dart: unchanged configuration is a no-op; query-only `go` produces a zero-edit
  prepare, retains route/State/presentation IDs, publishes new location only
  after committed settlement, and preserves ordering and native cancellation.
- Wire: zero count round-trips only for action 1; malformed identity, count,
  revision and trailing bytes still reject; nonzero edits keep current rules.
- iOS/Android: prior nonempty stack accepts zero edit with exact projection,
  emits began/settled/released once, advances revision once, preserves native
  presenter, and rejects empty-stack, stale, conflicting and interleaved work.
- Recovery: duplicate prepare/ack and explicit status/evidence replay work
  through the accepted terminal phases; reset/retirement keep their boundaries.
- Mounted ingress: the original W06 query-only warm delivery passes through
  the encoder and native settlement evidence without a fabricated transition.

## Consequences and non-goals

This is a navigation presentation delta of length zero, not a promise that
ordinary widget/property mutation batches are empty. Retained route content may
rebuild and mutate its existing native subtree through the canonical pipeline.
The host does not parse a URI or infer Dart query semantics. No public API,
native route type, gesture behavior, animation policy, or URL scheme is added.

## Reversal conditions

If focused native tests show that the existing prepare/acknowledgement slot
cannot safely validate and settle an unchanged projection, return to owner
review with that evidence before selecting a distinct action or version change.

# ADR-0032: Native URI ingress and deep-link delivery

- **Status:** Accepted by explicit project-owner approval on 2026-10-07
- **Date:** 2026-10-07
- **Phase:** 14E architecture approved; implementation IN PROGRESS
- **Extends:** [ADR-0023](0023-native-navigation-and-routing.md), [ADR-0030](0030-router-location-and-driver-contract.md), and [ADR-0031](0031-router-policy-and-redirect-continuation.md)
- **Evidence and alternatives:** [Phase 14E pre-implementation audit](../tasks/phase_14e_deep_link_preimplementation_audit.md)

## Context

ADR-0023 already assigns URI ingress to one native application composition root
and requires an immutable `(host-incarnation, delivery-sequence)` identity, an
initial slot, ordered warm envelopes, acknowledgement, and session separation.
ADR-0030 gives RouterDriver a canonical path/query `Uri` and gives Navigator the
only logical stack and transaction authority. ADR-0031 supplies asynchronous
policy, latest-request staleness, and original-intent retry. None specifies how
the generated application's OS callbacks hand an external URI to that existing
pipeline or how `router.defaultLocation` yields to a cold link.

The current generated iOS app uses a scene delegate and one window. Its
AppDelegate starts the Flutter engine; neither delegate receives links for
Natively today. The Android app uses a `singleTop` FragmentActivity with only a
launcher filter and no `onNewIntent`. NativeApp.router currently begins
`router.defaultLocation` when its Navigator mounts. No native initial URI slot
is connected to bootstrap. A URI can arrive before Dart registers a callback.

Existing abstractions inspected: the single application root and RuntimeSession,
FFI event bridge, Navigator request generation and transaction queue, RouterDriver,
RouterIntent, RouterConfiguration, the private redirected-intent request, iOS
SceneDelegate/AppDelegate, Android MainActivity, and the generated project
scaffolds. A control-specific native event cannot hold an initial URI before Dart
registration, but a second router or navigation queue is unnecessary.

## Decision

### Platform delivery and narrow handoff

The OS delivers the original external URI to the generated application. For the
current scene-backed iOS configuration, the designated SceneDelegate consumes a
cold Universal Link from `connectionOptions.userActivities` and a warm Universal
Link from `scene(_:continue:)`. If custom schemes are admitted later, the same
owner uses `connectionOptions.urlContexts` and `scene(_:openURLContexts:)`.
AppDelegate and the FlutterSceneDelegate superclass must not independently
allocate identities for an already designated scene delivery. A targeted callback
test must confirm their forwarding behavior before implementation.

Android consumes a cold `ACTION_VIEW` `Intent.data` in MainActivity `onCreate`
and a warm delivery in `onNewIntent` when its existing `singleTop` Activity is
reused. Activity recreation and a new task can enter `onCreate`; the host must
distinguish a fresh OS delivery from an old saved Intent. Keep current task and
Back semantics; do not change launchMode to force a particular callback.

The ADR-0023 native-root ingress coordinator creates one envelope and identity
at the designated callback, before URI mapping. It retains a cold envelope in
its initial slot until the Dart session accepts it, and forwards later envelopes
in delivery-sequence order. One narrowly scoped bootstrap/session bridge read
must make the initial envelope available before `NativeApp.router` chooses its
initial location. The bridge then delivers warm envelopes and acknowledges each
identity. A bootstrap ingress wire extension, if needed, carries only original
URI, existing ingress identity, session epoch, and acknowledgement; it is
separate from native-node events and navigation mutation/settlement records.
Its precise versioned ABI layout must be specified and tested before coding it.
No polling, timer, global queue, second engine, or native logical router is added.

### External URI to application location

Application project configuration declares exact admitted HTTPS origin(s) and
optional literal path prefixes. That same source drives generated iOS/Android
association declarations and the bootstrap mapper. Native callbacks do not
strip a host or interpret a route. The mapper validates scheme, authority,
prefix, escaping and the admitted path/query subset, then produces ADR-0030's
canonical application `Uri`. Prefixes match at path-segment boundaries;
ambiguous overlapping declarations are rejected during configuration validation.
The first subset rejects userinfo, unsupported ports/origins, malformed
escapes and non-hierarchical paths. The accepted ADR-0030 amendment also
preserves the fragment. Mapping preserves query and fragment information without
lossy or double decoding, including the order of repeated values for one query
name. Ordering between distinct query names is not a route-identity guarantee;
canonical identity, equality and generated ordering remain governed by ADR-0030.
Ingress does not create another query canonicalisation contract. Mapping is
independent of route names and of the built-in
Router. No public Dart mapping API or alternate location model is introduced.
Custom schemes and general URL rewriting require a separate admission decision.

The application owner supplies the external association files and signing proof:
Apple App Site Association and Android `assetlinks.json`. Generated projects
receive matching Associated Domains entitlements and Android
`ACTION_VIEW`/`DEFAULT`/`BROWSABLE` App Link filters with verification. Neither
framework binaries nor the Counter example hard-code an application's domain.
The CLI must preserve app configuration across regeneration. Forced URL dispatch
does not prove OS domain association; association is verified separately.

### Initial precedence and warm operation

If the initial slot is empty, `NativeApp.router` uses
`router.defaultLocation`. A valid cold envelope wins before default-location
policy or native preparation starts and becomes one existing `go` request. It
does not first commit Home or create a hidden provisional route. If a later
delivery arrives before the first route commits, it is a distinct warm envelope
and supersedes unresolved earlier policy by Navigator's existing generation,
scope, revision and session rules. Its ordering comes from the native sequence,
not its URI string.

Warm links also use `RouterIntentKind.go`: an external URI expresses a desired
application location and hierarchy, reconciled in one ordinary Navigator
transaction. Shared compatible prefixes retain logical/native identity. A
no-op configuration does not prepare native content. An accepted UIKit/Android
interaction keeps its native ownership; the resulting `go` waits in the
existing transaction queue and revalidates after native settlement. No
deep-link-specific push stack or transition path exists.

Both cold and warm links call the same public
`RouterDriver.resolve(RouterIntent, RouterSnapshot)` contract. A third-party
driver receives the same canonical location and can return an ordinary
RouterConfiguration using only package:natively exports. The built-in Router
and alternative drivers share Navigator's guard/reconciliation contract.
`Navigator` without a RouterDriver remains independently imperative and does
not consume app-root ingress. No new RouterDriver method or public result
request is added.

### Policy, identity, results and lifecycle

The link enters the accepted Phase 14D policy path. Ancestor guards run, so a
link to a terminal sheet/modal must resolve a valid admitted page presenter.
Redirect to Login commits a real route. Its private original `go` intent retains
the deep-linked application location and is retried by `refreshListenable` or
explicit reevaluation. There is no hidden protected route. An external link
has no caller-owned typed result Future and never binds another request's
result. A successful competing warm `go` may abandon an earlier redirected
typed push/replace request only after that competing transaction commits;
failure or native cancellation does not.

Reuse ADR-0023's `(host-incarnation, delivery-sequence)` identity; do not add a
second ID or deduplicate by URI. A repeated forwarding of one envelope uses
the same ID and is idempotent. Two genuine opens of the same URL have different
IDs and both enter request ordering. The native coordinator retains only pending
envelopes and acknowledgement, never a route stack. Dart uses the existing
native-process session epoch and Navigator request generation to reject late
old-session and stale asynchronous work. A warm envelope never becomes a second
initial envelope merely because Dart has not mounted yet.

Compatible hot reload retains the current session, consumed-ingress state and
Navigator/native identity; it does not reread the cold URI. Hot restart closes
the old callback epoch and resets native presentations through the existing
host contract. Only an unconsumed envelope may rebind with the same identity;
a genuinely new OS delivery gets a new identity. Process/host recreation creates
a new host incarnation. Android stale saved Intent and iOS scene-restoration
activities are not automatically classified as fresh user opens.

Malformed or unsupported external input, unmatched location and policy errors
retain the current committed configuration and report once through the Dart
application Zone/error channel. Cold failure with no committed route does not
silently fall back to `router.defaultLocation`. Expected supersession and stale
old-session callbacks are acknowledged/diagnosed without a new application
error. Delivery acceptance and route transaction settlement are separate events.

### Ownership and verification boundary

- **OS/UIKit/Android:** URI delivery, task/scene, presentation, Back and native
  interaction.
- **Native application root/session bridge:** one delivery envelope, identity,
  pre-Dart handoff and acknowledgement; no route matching.
- **App configuration/bootstrap mapper:** admitted external authority and
  deterministic conversion to the canonical application location.
- **RouterDriver:** location interpretation and accepted policy.
- **Navigator:** sole logical stack, request ordering, route lifetimes/results,
  reconciliation, native transaction and settlement.

Before Phase 14E acceptance, prove cold/warm OS delivery on generated iOS and
Android apps, association separately, duplicate/replay distinction, current
session/restart boundaries, third-party driver delivery, guarded nested page
plus terminal overlay, focus/IME, native Back, no-op/shared-prefix minimality,
and the [audit's race matrix](../tasks/phase_14e_deep_link_preimplementation_audit.md).
The initial-slot bridge and callback ownership each require one focused test
before implementation claims. Existing 14A–14D acceptance remains evidence at
its recorded scope. Phase 14E and Phase 14 completion require their own
project-owner review.

## Consequences

The generated projects and bootstrap/session bridge acquire narrowly scoped
link-delivery responsibilities. A versioned ingress-only C ABI addition may be
needed; this ADR does not authorize an unspecified navigation ABI change. The
existing public RouterDriver and Navigator contracts stay stable. Apps declare
their actual associated origins and maintain remote association proofs.
An invalid cold link reports an error with no fabricated route, so the app must
provide an explicit error experience if desired. The first HTTPS subset does
not claim custom scheme, fragment, restoration or Flutter Router equivalence.
The navigation public surface remains experimental until separately promoted.

## Project-owner clarifications — 2026-10-07

`UIScene.ConnectionOptions.userActivities` is an unordered `Set`. Never allocate
delivery sequence from its iteration order. Before implementing cold iOS ingress,
probe the generated scene lifecycle for `SceneDelegate` versus
`FlutterSceneDelegate`/`AppDelegate` forwarding, duplicate callback observation,
and whether one cold connection can contain multiple supported browsing
activities. If multiple candidates are possible, establish a deterministic
admission rule before production code; Set order, URI lexical order and
timestamps do not establish user-delivery order. The designated SceneDelegate
remains the consuming owner unless the probe contradicts that ownership.

Android retains `singleTop`. Cold capture uses the actual `ACTION_VIEW` Intent
delivered to Activity creation; warm capture uses the Intent argument passed to
`onNewIntent`. An old saved/original Intent visible during recreation is not a
fresh delivery. Calling `setIntent` requires a separate justification and is not
an ingress-identity mechanism.

## Alternatives considered

- **Native route matching or raw URL forwarding to every RouterDriver:** rejected;
  each would move application mapping across the wrong ownership boundary.
- **Built-in-Router-only URL mapping:** rejected; breaks the third-party driver
  contract without a platform reason.
- **Cold Home then link navigation:** rejected; creates a visible/provisional
  hierarchy and violates cold precedence.
- **Warm push or replace:** rejected; neither expresses an external desired
  whole location and nested hierarchy as consistently as existing `go`.
- **URI-string deduplication or timer windows:** rejected; cannot distinguish a
  callback replay from two real opens of the same URL.
- **Global link queue, extra Navigator or native logical router:** rejected;
  duplicates already accepted ownership.
- **General URL rewrite API/custom schemes in the first slice:** deferred;
  no current requirement justifies their additional authority/security rules.

## Reversal conditions

Revisit this decision only if official platform behavior or a focused test of
the generated app proves the designated callback cannot uniquely own delivery,
the initial envelope cannot be handed to Dart before default-route admission,
or the canonical RouterDriver contract cannot express a required valid
application location. Record the concrete evidence and approve a revised ADR
before changing ownership, ABI shape or the public API. A platform callback
variation alone should be handled within the same single-ingress ownership
unless it changes these invariants.

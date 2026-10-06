# ADR-0031: Router policy and redirect continuation

- **Status:** Proposed; project-owner architecture approval required
- **Date:** 2026-10-06
- **Phase:** 14D pre-implementation audit only; Phase 14D is not started
- **Extends:** [ADR-0030](0030-router-location-and-driver-contract.md)
- **Evidence and API alternatives:** [Phase 14D pre-implementation audit](../tasks/phase_14d_policy_preimplementation_audit.md)

## Context

Accepted ADR-0030 deliberately declares `RouterDriver.resolve` as
`FutureOr<RouterConfiguration>` but Phase 14C admits only synchronous resolution.
Its final configuration and Navigator transaction model can accommodate policy
that resolves before native preparation. They do not, however, distinguish a
policy redirect from URI canonicalization, or specify typed denial, stale async
requests and generic continuation. Those omissions are acceptable in 14C and
require a separate approved contract before Phase 14D implementation.

Existing abstractions inspected: `RouterDriver`, `RouterIntent`, `RouterSnapshot`,
`RouterConfiguration`, `NativeRoute`, `NativeRouteState`, Navigator's committed
revision, Router generation, scope/session identity, route lifetime/result and
native settlement machinery.

Reason new public values are proposed: existing values cannot report a true
redirect to an alternative driver, carry the immutable matched guard context,
distinguish policy denial from invalid configuration or retain an intended
destination after an intermediate route settles. The driver method itself
does not need to change.

## Proposed decision — pending approval

The intended public shape, shown for review rather than as implemented code, is:

```dart
typedef RouteGuard = FutureOr<RoutePolicyDecision> Function(
  RoutePolicyContext context,
);

final class RoutePolicyContext {
  RouterIntent get originalIntent;
  NativeRouteState get candidate;
  RouterSnapshot get snapshot;
}

sealed class RoutePolicyDecision {
  factory RoutePolicyDecision.allow();
  factory RoutePolicyDecision.redirect(String location);
  factory RoutePolicyDecision.deny();
}

NativeRoute({
  // Existing parameters remain unchanged.
  RouteGuard? guard,
});

RouterConfiguration({
  // Existing parameters remain unchanged.
  RouterIntent? redirectedFrom,
});

RouterContinuation? NavigatorState.redirectContinuation;
Future<void> NavigatorState.resumeContinuation(RouterContinuation token);
Future<void> NavigatorState.reevaluateRoutes();
```

`RouterPolicyException` would expose `RouterPolicyFailureReason` with `denied`,
`invalidRedirect`, `unmatchedRedirect`, `redirectCycle` and `redirectLimit`;
unexpected guard errors retain their original error/stack. This sketch
does not assert that Dart accepts the abbreviated constructor declarations
as complete source code.

1. Preserve `FutureOr<RouterConfiguration> RouterDriver.resolve(RouterIntent,
   RouterSnapshot)`. The driver returns only a final allowed configuration;
   policy errors/denial are failures, never fake hierarchies. Built-in Router
   resolves an entire redirect chain internally, without recursively invoking
   public `resolve`.
2. Add one optional `RouteGuard` to `NativeRoute`, returning
   `FutureOr<RoutePolicyDecision>`. Decisions are `allow`, `redirect` to a
   developer-facing location string, or `deny`. Guards receive immutable
   `RoutePolicyContext` with original intent, matched `NativeRouteState` and
   committed `RouterSnapshot`; they receive no `BuildContext`. Application
   state is injected/captured by the app, never owned by Router.
3. Match a candidate, then run its ancestor guards root-to-leaf, one at a
   time. A redirect rematches from the root and restarts that ordering while
   preserving the original operation kind. Detect a repeated `(canonical URI,
   matched-definition ancestry, original kind)` key as a cycle. Canonical URI
   uses ADR-0030's matched path spelling and sorted query-name order while
   preserving each name's repeated-value order; raw input spelling is not a
   cycle key. A separate 16-hop limit catches non-repeating chains. Only a
   final hierarchy may enter a Navigator transaction or native preparation.
4. Extend final `RouterConfiguration` with optional `redirectedFrom` containing
   the original canonical `RouterIntent` **only when policy actually redirected**.
   This is **request-resolution provenance only**, not route configuration or
   a second policy-decision protocol. An alternative driver can populate it;
   Navigator validates it against the pending request. Canonicalization alone
   must not populate it. It is excluded from logical route identity,
   `NavigationPage` compatibility, hierarchy equality/no-op detection,
   committed location, `NativeRouteState`, native presentation identity and
   retained route configuration. Direct `/login` and redirected `/login` have
   the same logical hierarchy when their actual route configuration is equal.
   Provenance by itself cannot cause a native transaction. A valid redirected
   `go` resolving to an already committed `/login` may attach continuation to
   that existing target after no-op admission, without replacing its lifetime.
5. Navigator captures its existing scope, epoch, committed revision, top route
   lifetime and Router generation before awaiting `resolve`. It rejects stale
   results/errors after a newer same-scope intent, committed Back/top change,
   restart or retirement, and revalidates at transaction dequeue. If policy
   completes while an accepted native Back gesture is active, the ordinary
   Navigator operation waits in the existing transaction queue until that
   interaction terminates and releases. Cancellation permits the request only
   if its captured identities remain current; commit makes it stale. Native
   Back stays available while policy awaits. Guard Futures are observed but
   cannot be assumed physically cancellable.
6. A redirected `push` remains a push, redirected `replace` remains a tail
   replacement, and redirected `go` remains exact-hierarchy reconciliation.
   Their public result/settlement Futures belong to the final redirect route
   or `go` operation, never to an unpresented original destination. A
   `pushPath<AccountResult>('/account')` redirected to a Login route whose
   declared result type is incompatible with `AccountResult` **fails before
   native work**; the redirect is not transparent to that typed call. This is
   an intentional restriction requiring project-owner approval, not an
   instruction to erase the mismatch with `Object?`. Compatible redirects
   retain the existing one-real-route Future contract. Incompatible replacement
   parents likewise fail before native work. Denial/errors preserve committed
   state/results. Native cancellation remains governed by the existing
   transaction contract.
7. Choose **operation-preserving continuation**, not unconditional `go`.
   After a redirected target settles (or an identical target is admitted as a
   no-op), Navigator may expose a single-use immutable `RouterContinuation`
   containing the original canonical URI/kind. Internally it also retains the
   minimum existing route-lifetime provenance: the committed anchor prefix
   left by the original operation, the redirect-only suffix and target
   lifetime, plus scope/epoch/settled revision. This is not a second stack.
   Explicit `resumeContinuation` consumes it, re-runs policy for the original
   intent, and requests **one** normal Navigator transaction. A resumed push
   compares the redirect-only suffix with the protected destination's ancestry,
   retains any compatible shared prefix, and replaces the remainder with the
   required unmatched ancestry and a new leaf above the retained source stack;
   a resumed replace swaps the redirect target for a new leaf above its retained
   prefix; a resumed go reconciles to the exact protected hierarchy. The
   non-shared redirect suffix is removed only on successful settlement. Existing
   compatible route lifetimes remain; disposed routes are never revived.
   Native cancellation leaves the redirect target and token's committed
   hierarchy intact, but the consumed token cannot be reused. Parent/top
   incompatibility or changed anchor rejects before native work. It expires on
   newer explicit navigation, committed Back, target dismissal, retirement or
   restart. Abandonment has no pending result or hidden navigation.
8. `NavigatorState.reevaluateRoutes()` is an explicit same-driver `go`
   resolution of the committed routed location. An unchanged allowed
   configuration is a no-op retaining State/native identity/results. A redirect
   uses ordinary go settlement. **Deny during reevaluation retains the already
   committed route**; denial has no destination with which to evict it. An app
   that must remove access must redirect to an allowed destination. There is no
   global reactive listener and no new `RouterDriver` method.

### Continuation stacks and result boundary

The redirect target is a real committed route. Each admission/resumption is
atomic under ADR-0030; there is no partially committed destination hierarchy.
The examples assume top-level Account and Login unless a matched parent is
shown. `Login` may be a one-entry redirect suffix or a matched ancestry such as
`[Auth, Login]`.

| Original request | Redirect settles | Resume after policy allows |
| --- | --- | --- |
| `[Home]` + push Account | `[Home, Login]` | `[Home, Account]`; Home lifetime retained, Login settles null after replacement. |
| `[Home, Product]` + push Account | `[Home, Product, Login]` | `[Home, Product, Account]`; both source lifetimes retained. |
| `[Home, Profile]` + replace Account | `[Home, Login]`; Profile settles null at this first settlement | `[Home, Account]`; Profile is **not** revived. |
| `[Home]` + go Account | `[Login]` | `[Account]`; exact-hierarchy go on both legs. |
| `[Home, Product]` + push nested `/account/settings` | `[Home, Product, Login]` | `[Home, Product, Account, Settings]`; the required unmatched destination ancestry is appended. |
| `[Home, Product]` + push nested `/account/settings`, redirected to `/auth/login` | `[Home, Product, Auth, Login]` | `[Home, Product, Account, Settings]`; the entire redirect-only `[Auth, Login]` suffix is replaced atomically. |

A redirect for `replace` to a target with unmatched required parents is rejected
before the first native transaction under ADR-0030; continuation does not make
an otherwise illegal replacement legal. The retained anchor/suffix is validated
against actual committed lifetime IDs at resume and again when dequeued. A
later explicit navigation or native Back commit invalidates it.

The original `push`/`replace` `Future<T?>` belongs to Login (the final **first-leg**
redirect leaf) if its declared result type is compatible with `T`. If Login
succeeds by changing app auth state and its widget calls `resumeContinuation`,
that Future remains pending until the resumed transaction removes Login, then
completes with Login's removal result (normally `null`) after native settlement.
It does **not** deliver Account's eventual result. If Login is dismissed
instead, its own dismissal result completes the Future and the continuation
expires. Callers requiring `AccountResult` from Account cannot treat the
redirected `pushPath<AccountResult>` as transparent; they must choose an
explicit separately typed navigation flow. A resumed Account lifetime owns its
own result internally; `resumeContinuation` returns `Future<void>` for this
new operation's settlement, not a route-result Future. Making the original
Future follow Account would break ADR-0030's one-route ownership. A separate
policy acknowledgement/result API could avoid that mismatch but would add a
second public completion concept; neither is admitted here.

### First asynchronous location

`NativeApp.router` only composes the public Navigator and supplies its driver.
The Navigator is already mounted when its `NavigationMountedHost` provides
`NavigationTransactions` and `_mounted` requests `defaultLocation`. The current
host starts with an empty committed list/revision zero and can render its
container with no presentation children; an empty hierarchy is forbidden as a
*resolved configuration*, not as this temporary pre-first-commit state.
NavigatorState owns the pending async resolution, its request/epoch/scope/
generation identity and eventual first `reconcile`. No `NativeApp`-owned queue,
hidden page, fake root, second stack or native preparation is needed. Session
reset/hot restart or scope retirement invalidates the captured epoch/identity;
late values/errors are observed and ignored. A current startup denial/error is
forwarded exactly once with its stack to the captured application Zone's
uncaught-error handler, leaves the mounted
Navigator with no committed route, and never silently falls back to `/`.
After final policy resolution, Navigator validates redirect provenance against
the original default-location intent, prepares only the allowed final hierarchy,
and attaches a continuation to its actual redirect target after settlement
(or valid no-op admission). This uses the existing first-transaction ownership
boundary; application-specific loading/error UI is outside this ADR.

The names above are proposed Natively-specific APIs, not currently supported
symbols. A full declaration/API-fidelity audit and tests remain necessary in
implementation. The detailed outcome, race and acceptance matrices are in the
linked audit; they are normative for this proposal if accepted.

## Ownership and consequences

Router/driver owns matching and policy. Navigator owns the sole logical stack,
request staleness, continuation validity, route lifetimes/results, queue,
revision and native settlement. UIKit/Android own presentations, gestures and
transitions. No native policy engine, new navigation ABI, second queue, hidden
loading page or second logical location model is introduced. Phase 14E may pass
a canonical ingress intent into this same pipeline but URI delivery remains
outside this decision.

## Alternatives considered

- Nullable string redirect callback with an app-managed `next` query parameter:
  less API, but no typed denial or generic continuation, and result/provenance
  semantics become ambiguous for third-party drivers.
- A new `RouterDriver` resolution-result union or method: more expressive,
  but changes the accepted extension interface although `FutureOr` can already
  carry final successful configurations.
- Reactive auth-specific protected-screen stack: duplicates or bypasses the
  existing Navigator lifetime and settlement owner.
- Guard callback with `BuildContext`: the destination has no mounted Element
  before policy; a source Element may retire while an async guard awaits.

## Reversal conditions

Revisit this decision if an independently reproducible acceptance test proves
that a final configuration plus narrow provenance cannot express redirect
result ownership or third-party policy without violating ADR-0030, or if
platform/native interaction reveals that policy cannot complete before
presentation. Do not broaden native ownership by implementation convenience.

**Approval gate:** This ADR is proposed only. Accepted ADR-0030 remains in
force. Phase 14D implementation requires explicit project-owner approval of
this successor decision.

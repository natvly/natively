# ADR-0031: Router policy and redirect continuation

- **Status:** Accepted by explicit project-owner architecture approval on 2026-10-06; public guard API corrected twice by the project owner on 2026-10-06
- **Date:** 2026-10-06
- **Phase:** 14D architecture approved and implementation authorised; Phase 14D is not started
- **Extends:** [ADR-0030](0030-router-location-and-driver-contract.md)
- **Evidence and API alternatives:** [Phase 14D pre-implementation audit](../tasks/phase_14d_policy_preimplementation_audit.md)

## Context

Accepted ADR-0030 deliberately declares `RouterDriver.resolve` as
`FutureOr<RouterConfiguration>` but Phase 14C admits only synchronous resolution.
Its final configuration and Navigator transaction model can accommodate policy
that resolves before native preparation. They do not, however, distinguish a
policy redirect from URI canonicalization, or specify stale async
requests and generic continuation. Those omissions are acceptable in 14C and
require a separate approved contract before Phase 14D implementation.

Existing abstractions inspected: `RouterDriver`, `RouterIntent`, `RouterSnapshot`,
`RouterConfiguration`, `NativeRoute`, `NativeRouteState`, Navigator's committed
revision, Router generation, scope/session identity, route lifetime/result and
native settlement machinery.

Reason new public values are admitted: existing values cannot report a true
redirect to an alternative driver or retain an intended destination after an
intermediate route's presentation transaction commits. The existing immutable
`NativeRouteState` already supplies the candidate location and parameters to a
guard; no additional public context wrapper is needed.
The driver method itself does not need to change.

## Decision

The accepted public shape, shown as a contract sketch rather than implemented code, is:

```dart
typedef RouteGuard = FutureOr<String?> Function(
  NativeRouteState state,
);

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

`null` allows the candidate; a non-null developer-facing location string
redirects to that location. A `Future<String?>` supplies the same two outcomes
asynchronously. `RouterPolicyException` will expose
`RouterPolicyFailureReason.invalidRedirect`, `.unmatchedRedirect`,
`.redirectCycle` and `.redirectLimit`; unexpected guard errors retain their
original error/stack. This sketch
does not assert that Dart accepts the abbreviated constructor declarations
as complete source code.

Ordinary application policy can therefore be written without a decision object:

```dart
NativeRoute(
  path: '/account',
  guard: (state) => session.isSignedIn ? null : '/login',
  builder: (context, state) => const AccountPage(),
)
```

Preserve ADR-0030's synchronous validation boundary for malformed developer
input and other pre-policy request validation. **Once policy evaluation begins,**
guard callback throw, invalid or unmatched redirect, redirect cycle or
limit, and stale/superseded async policy must error the returned navigation
operation Future. This is true whether a guard returns or throws synchronously
or completes asynchronously. Synchronous policy execution must not make these
failures escape the navigation call synchronously. The original error and stack
from an unexpected guard throw are preserved. Initial-location resolution has
no caller-owned operation Future; its current failure uses the startup error
channel specified below.

1. Preserve `FutureOr<RouterConfiguration> RouterDriver.resolve(RouterIntent,
   RouterSnapshot)`. The driver returns only a final allowed configuration;
   policy errors are failures, never fake hierarchies. Built-in Router
   resolves an entire redirect chain internally, without recursively invoking
   public `resolve`.
2. Add one optional `RouteGuard` to `NativeRoute`, returning
   `FutureOr<String?>`. `null` allows the matched destination; a non-null
   developer-facing location redirects. Guards receive the existing immutable
   `NativeRouteState` directly (candidate location, path parameters and query
   parameters), with no `BuildContext`, Element, Navigator lifetime or native
   ownership. This state may be created before route content mounts. The original
   intent, committed snapshot and request/lifetime provenance remain internal to
   Router/Navigator for continuation and staleness. Application state is captured
   by the app, never owned by Router.
   There is no public `deny()` result or `RouterPolicyFailureReason.denied`:
   ordinary access rejection redirects to an appropriate destination. A guard
   may throw an exceptional error; it is not a third normal policy outcome.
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
   an approved intentional restriction, not an
   instruction to erase the mismatch with `Object?`. Compatible redirects
   retain the existing one-real-route Future contract. Incompatible replacement
   parents likewise fail before native work. Policy errors preserve committed
   state/results. Native cancellation remains governed by the existing
   transaction contract.
7. Choose **operation-preserving continuation**, not unconditional `go`.
   After the navigation transaction presenting/reconciling a redirect target
   **successfully commits and settles** (or an identical target is admitted as
   a no-op), Navigator may expose a single-use immutable `RouterContinuation`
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
   uses ordinary go settlement. A policy error during reevaluation retains the
   already committed route. An app that must remove access redirects to an
   allowed destination; `null` retains the current route. There is no global
   reactive listener and no new `RouterDriver` method.

### Continuation stacks and result boundary

The redirect target is a real committed route. “Redirect settlement” here means
successful settlement of the transaction that presents or reconciles that
route; it does **not** mean completion of the target's route-result/`popped`
Future. Once Login is committed and current, its continuation is available while
Login's own result Future remains pending. Each admission/resumption is
atomic under ADR-0030; there is no partially committed destination hierarchy.
The examples assume top-level Account and Login unless a matched parent is
shown. `Login` may be a one-entry redirect suffix or a matched ancestry such as
`[Auth, Login]`.

| Original request | Redirect transaction commits | Resume after policy allows |
| --- | --- | --- |
| `[Home]` + push Account | `[Home, Login]` | `[Home, Account]`; Home lifetime retained, Login's result Future completes with null after replacement. |
| `[Home, Product]` + push Account | `[Home, Product, Login]` | `[Home, Product, Account]`; both source lifetimes retained. |
| `[Home, Profile]` + replace Account | `[Home, Login]`; Profile's result Future completes with null after the first transaction commits | `[Home, Account]`; Profile is **not** revived. |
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
it may do so while Login is current, before Login's result Future completes.
That Future remains pending until the resumed transaction removes Login, then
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
late values/errors are observed and ignored. A current startup policy error is
forwarded exactly once with its stack to the captured application Zone's
uncaught-error handler, leaves the mounted
Navigator with no committed route, and never silently falls back to `/`.
After final policy resolution, Navigator validates redirect provenance against
the original default-location intent, prepares only the allowed final hierarchy,
and attaches a continuation to its actual redirect target after the presenting
transaction commits (or valid no-op admission). This uses the existing
first-transaction ownership boundary; application-specific loading/error UI is
outside this ADR.

The names above are accepted Natively-specific APIs, not currently supported
symbols. A full declaration/API-fidelity audit and tests remain necessary in
implementation. The detailed outcome, race and acceptance matrices are in the
linked audit and are normative for this accepted decision.

## Ownership and consequences

Router/driver owns matching and policy. Navigator owns the sole logical stack,
request staleness, continuation validity, route lifetimes/results, queue,
revision and native settlement. UIKit/Android own presentations, gestures and
transitions. No native policy engine, new navigation ABI, second queue, hidden
loading page or second logical location model is introduced. Phase 14E may pass
a canonical ingress intent into this same pipeline but URI delivery remains
outside this decision.

## Alternatives considered

- Typed `RoutePolicyDecision.allow/redirect/deny` values: express three normal
  outcomes, but require wrappers for ordinary allow/redirect and add a public
  denial case without an accepted observable need. The project-owner amendment
  selects nullable string results instead. ADR-0023's earlier broad
  allow/deny/redirect sketch is refined by this narrower Phase 14D contract.
- Nullable string redirect callback with an app-managed `next` query parameter:
  the return type is accepted, but app-managed continuation is rejected because
  it loses the original operation kind and blurs result/provenance ownership.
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

**Approval record:** The project owner explicitly accepted this ADR on
2026-10-06 with the operation-Future failure boundary and redirect-transaction
settlement terminology above. On 2026-10-06 the project owner first amended the
public guard API to nullable-string allow/redirect and removed the typed
decision/ordinary denial API, then explicitly corrected the callback parameter
to the existing `NativeRouteState` instead of a redundant wrapper.
The final accepted declaration is `FutureOr<String?> Function(NativeRouteState)`.
This decision extends ADR-0030 without changing its existing route-result
ownership. Phase 14D implementation remains authorised but has not started;
Phase 14E has not started and Phase 14 overall remains in progress.

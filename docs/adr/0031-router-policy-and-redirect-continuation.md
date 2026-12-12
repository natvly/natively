# ADR-0031: Router policy and redirect continuation

- **Status:** Accepted by explicit project-owner architecture approval on 2026-10-06; public guard API and reactive refresh corrected on 2026-10-06; automatic redirected-intent reevaluation, public continuation removal and deferred typed-result binding approved on 2026-10-07.
- **Date:** 2026-10-06
- **Phase:** 14D architecture approved; production implementation began 2026-10-06; Phase 14D COMPLETE by project-owner approval 2026-10-07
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

### Builderless route declarations

Owner-approved on 2026-12-04. A `NativeRoute` may omit its `builder`
when it declares a `guard`. It remains a named or unnamed match in the
route tree and may have child routes. It contributes no page, key,
presentation or native Back entry. A builderless route accepts only the
default page presentation value because it cannot present an overlay.
The public `builder` property is nullable.

A builderless guard receives the full canonical candidate location and
its decoded path and query parameters. This lets a parent redirect its
own URL and return null for a matched child. Existing page builders and
route-level guards on page declarations keep their matched-prefix state.
The Router-wide guard keeps its existing priority and full candidate
state. If policy reaches a builderless terminal match without a
redirect, resolution fails with `RouterPolicyFailureReason.missingRedirect`
before a navigation transaction. A redirect-only default or named
location is statically matched without invoking policy, then resolved
through the existing policy evaluator when opened. Bound sidebar section
destinations continue to require concrete page declarations.

The built-in Router keeps matched states separate from the page
configuration it returns after policy. The existing driver configuration,
Navigator transaction, and native presentation contracts are unchanged.
The precedent is `GoRoute`'s redirect-only behavior, verified against
go_router 17.5.0. Natively keeps its existing `RouteGuard` signature and
failure ownership.

### Router-wide guard amendment

Owner-approved on 2026-11-28. The built-in Router accepts
`RouteGuard? guard` and exposes the same value through `Router.guard`. It uses
the existing `FutureOr<String?> Function(NativeRouteState)` contract.

After matching each candidate, Router calls its guard with the leaf's
immutable state. The state contains the full canonical destination and all
decoded path and query parameters. A null result continues to the candidate's
route guards in root-to-leaf order. A redirect skips all remaining guards for
that candidate and restarts the same order on the new match, regardless of
which guard redirected. A request resolved through a Router without any
applicable guards still returns synchronously.

The [unmatched-location amendment](0030-router-location-and-driver-contract.md)
also runs the Router-wide guard before an unmatched page can render. Its state
has the requested URI and no path captures. Route-level guards require a full
match, and authored redirects still require a declared destination.

Default-location startup, configured incoming links, location and name
operations, and policy refresh use this same evaluator. Constructor
validation, named-location generation and route diagnostics may match a
location without evaluating policy. A refresh retries a pending original
intent when eligible, or evaluates the current routed location. The guard
belongs to the Router instance, so a separately owned Router applies its own
policy. Direct imperative pushes and replacements, and native Back or dismissal
of an existing route, retain their existing ownership and do not go through
location resolution.

Existing abstractions inspected include `RouteGuard`, `NativeRouteState`,
`Router._resolvePolicy`, Navigator request generations, the redirected-intent
retry, and the refresh subscription. The built-in Router owns guard order and
matching. Navigator keeps lifecycle, settlement and result ownership. UIKit
and Android keep presentation and interaction ownership. This amendment adds
one optional parameter to the existing evaluator. It needs no new abstraction,
driver method, native capability, mutation, or refresh path.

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

Future<void> NavigatorState.reevaluateRoutes();
```

The accepted built-in Router constructor additionally admits:

```dart
Router({
  // Existing parameters remain unchanged.
  RouteGuard? guard,
  Listenable? refreshListenable,
});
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
   Router/Navigator for redirected-intent retry and staleness. Application state is captured
   by the app, never owned by Router.
   There is no public `deny()` result or `RouterPolicyFailureReason.denied`:
   ordinary access rejection redirects to an appropriate destination. A guard
   may throw an exceptional error; it is not a third normal policy outcome.
3. Match a candidate, then run the Router guard and its route guards
   root-to-leaf, one at a time. A redirect rematches from the root and restarts that ordering while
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
   `go` resolving to an already committed `/login` may retain the original
   redirected intent against that existing target after no-op admission,
   without replacing its lifetime.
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
   A redirected `pushPath<T>` or `replacePath<T>` retains its caller's typed
   completion as a private, unbound request. The redirect target is a real
   route with its own result; its declared result type is irrelevant to `T`.
   There is no protected route lifetime before policy admits the original
   destination. On successful final admission, check `T` against any concrete
   declared result constraint before native preparation. A broad declaration,
   including unannotated `NativeRoute(...)`, admits a narrower caller `T` and
   validates the eventual returned value through the typed caller request.
   An explicit `void` declaration remains a concrete constraint. Then bind the caller request once to that
   leaf's ordinary route-result settlement immediately after its transaction
   commits and before route lifecycle callbacks. A definitive type mismatch
   errors the caller request once, terminates the pending original intent and
   leaves the committed redirect target in place. Intermediate redirect routes
   never own or rebind the caller result. `go` has no route-result Future.
   Incompatible replacement parents still fail before native work. Native
   cancellation does not bind or abandon the pending request.
7. Preserve the original operation internally, rather than converting it to
   unconditional `go`. After the transaction presenting/reconciling a redirect
   target **successfully commits and settles** (or an identical target is
   admitted as a no-op), Navigator retains the original canonical URI/kind and
   minimum existing route-lifetime provenance: the committed anchor prefix,
   redirect-only suffix and target lifetime, scope/epoch and settled revision.
   This is not a second stack or public capability. On policy reevaluation,
   Navigator re-runs matching and guards for that original intent and requests
   **one** normal transaction if the final configuration changes. A retried push
   compares the redirect-only suffix with the protected destination's ancestry,
   retains any compatible shared prefix, and replaces the remainder with the
   required unmatched ancestry and a new leaf above the retained source stack;
   a retried replace swaps the redirect target for a new leaf above its retained
   prefix; a retried go reconciles to the exact protected hierarchy. The
   non-shared redirect suffix is removed only on successful settlement. Existing
   compatible route lifetimes remain; disposed routes are never revived.
   Native cancellation leaves the redirect target and pending intent intact.
   Parent/top incompatibility or changed anchor rejects before native work.
   The pending intent expires after a successful competing navigation, committed
   Back, target dismissal, retirement or same-isolate reset. If the intended
   route was never admitted, its pending caller result completes with `null`
   exactly once after that terminal outcome; a rejected or cancelled competing
   operation retains the pending intent and result. Hot restart destroys the
   old Dart isolate and cannot deliver to its former Futures.
8. `NavigatorState.reevaluateRoutes()` and reactive refresh use one evaluator.
   If a valid pending redirected intent exists, they retry that original
   operation first; otherwise they resolve the committed routed location as
   an ordinary same-driver `go`. An unchanged allowed
   configuration is a no-op retaining State/native identity/results. A redirect
   uses ordinary go settlement. A policy error during reevaluation retains the
   already committed route and any valid pending intent. An app that must remove access redirects to an
   allowed destination; `null` retains the current route. No new
   `RouterDriver` method is required.

### Accepted project-owner reactive-refresh amendment — 2026-10-06, corrected 2026-10-07

The project owner explicitly approved this correction on 2026-10-06. It
supersedes the explicit-only refresh choice in decision 8 and clarifies decision
7 only where an unchanged reevaluation must preserve its pending redirected intent; the
accepted guard, transaction and native-ownership contracts remain intact.

The built-in `Router` accepts an optional `Listenable? refreshListenable`, using
the existing public `natively_foundation` `Listenable` and `ChangeNotifier`
contracts. `Listenable` is already exported by `package:natively`; `ChangeNotifier`
is public through `package:natively_foundation` and is admitted through the
canonical `package:natively` barrel after the API-fidelity/export audit. No new
foundation type is required. Router does not own or dispose the
application-supplied Listenable.
An application state change and notification signal only that policy inputs may
have changed. Each mounted Navigator using that Router subscribes within its
own scope and requests reevaluation through the same path as
`NavigatorState.reevaluateRoutes()`. The 2026-10-07 correction gives a valid
pending original redirected intent precedence over the committed redirect target;
without one, the currently committed routed location is evaluated.
There is no global listener, authentication-specific service, second queue,
second stack, or new native/driver protocol. An imperative current route without
a routed location does not acquire one through notification.

An unchanged allowed configuration is a true no-op: preserve its logical route
lifetime, State, native presentation and result Future, and emit no native
navigation command. A redirect uses ordinary guarded `go` reconciliation and
settles through the existing transaction model. Policy failure retains the
committed route and reaches the same application error channel used for an
unawaited navigation failure; it must be observed exactly once. The explicit
`reevaluateRoutes()` Future remains available and uses the identical evaluator.

Coalesce notifications from one Listenable to one pending reevaluation per
Navigator within the same synchronous notification turn, using the latest
application state when that evaluation starts. Once an async evaluation has
started, a later notification is a newer intent even if revision and location
are unchanged: it supersedes the old evaluation using the existing Navigator
request generation. An explicit navigation or committed native Back likewise
invalidates it under decision 5. No timer, extra refresh generation, or native
command is needed while policy awaits. Independent Navigator scopes never share
a pending evaluation.

The Navigator subscription begins when its mounted Router association is
usable, switches atomically on a compatible Router update (including a changed
Listenable), and is removed on Router replacement, Navigator retirement,
disposal, NativeApp replacement, hot restart or session teardown. A callback
captured from an old subscription must fail the existing scope/session/router
identity checks. Compatible hot reload retains the same association when the
Router and Listenable identities are unchanged; if either changes, update the
subscription through the ordinary widget lifecycle. The Router itself never
becomes a global subscription owner.

If notification arrives while the initial async default-location policy is
pending, supersede that request and resolve the canonical default location
again with the latest inputs before any first native preparation. Multiple
synchronous startup notifications coalesce to one replacement resolution.
No provisional route, placeholder or second startup owner is admitted.

If `/account` redirected to `/login`, notification retries `/account` first,
even if Login has its own guard. If it still redirects to the identical Login
hierarchy, there is no native command or lifetime/result change and the pending
intent remains valid. If it redirects to MFA, one normal transaction replaces
the redirect-only suffix and retains the original intent for a later refresh.
If Account becomes allowed, the original push/replace/go semantics apply.
A directly opened Login without a pending intent instead reevaluates Login.
Request generation alone does not expire the pending intent on a no-op or
policy failure; committed revision, route lifetimes, scope and session still
validate it. Explicit newer navigation and committed native Back invalidate it.
No application-authored continuation call is required.

### Redirected-intent stacks and result boundary

The redirect target is a real committed route. “Redirect settlement” here means
successful settlement of the transaction that presents or reconciles that
route; it does **not** mean completion of the target's route-result/`popped`
Future. Once Login is committed and current, the original intent is retained
internally while Login's own result Future remains pending. Each admission/retry is
atomic under ADR-0030; there is no partially committed destination hierarchy.
The examples assume top-level Account and Login unless a matched parent is
shown. `Login` may be a one-entry redirect suffix or a matched ancestry such as
`[Auth, Login]`.

| Original request | Redirect transaction commits | Automatic retry after policy allows |
| --- | --- | --- |
| `[Home]` + push Account | `[Home, Login]` | `[Home, Account]`; Home lifetime retained, Login's result Future completes with null after replacement. |
| `[Home, Product]` + push Account | `[Home, Product, Login]` | `[Home, Product, Account]`; both source lifetimes retained. |
| `[Home, Profile]` + replace Account | `[Home, Login]`; Profile's result Future completes with null after the first transaction commits | `[Home, Account]`; Profile is **not** revived. |
| `[Home]` + go Account | `[Login]` | `[Account]`; exact-hierarchy go on both legs. |
| `[Home, Product]` + push nested `/account/settings` | `[Home, Product, Login]` | `[Home, Product, Account, Settings]`; the required unmatched destination ancestry is appended. |
| `[Home, Product]` + push nested `/account/settings`, redirected to `/auth/login` | `[Home, Product, Auth, Login]` | `[Home, Product, Account, Settings]`; the entire redirect-only `[Auth, Login]` suffix is replaced atomically. |

A redirect for `replace` to a target with unmatched required parents is rejected
before the first native transaction under ADR-0030; retry does not make
an otherwise illegal replacement legal. The retained anchor/suffix is validated
against actual committed lifetime IDs at retry and again when dequeued. A
later explicit navigation or native Back commit invalidates it.

The original `push`/`replace` `Future<T?>` remains unbound while Login or any
further policy-created redirect is current. Login never owns that caller result.
When a refresh or explicit reevaluation admits Account, the successful native
transaction creates Account's one real route lifetime and binds the pending
caller request to Account's normal result. Account's later pop delivers its
typed value to the original caller. A direct push of Login still uses Login's
own result. If Login is dismissed or a competing navigation successfully
commits before Account admission, the unbound caller request completes with
`null` after settlement. Native Back cancellation and failed competing
navigation leave it pending. An initial policy failure errors the original
caller Future; a later retry policy error reports through the reevaluation
Future or refresh Zone while preserving Login and the pending caller Future.
The reevaluation Future reports retry transaction settlement, not the final
route result. A final Account result-type mismatch terminates the request
before native preparation without removing Login. No result owner is migrated
between routes, and no protected route or second stack exists before admission.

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
and retains the original intent against its actual redirect target after the presenting
transaction commits (or valid no-op admission). This uses the existing
first-transaction ownership boundary; application-specific loading/error UI is
outside this ADR.

The public declarations above are Natively-specific experimental APIs. The
implementation and API-fidelity evidence are recorded in the linked audit and
Phase 14D acceptance record.

## Ownership and consequences

Router/driver owns matching and policy. Navigator owns the sole logical stack,
request staleness, pending redirected-intent validity, route lifetimes/results, queue,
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
The project owner also explicitly accepted the `refreshListenable` amendment
on 2026-10-06. On 2026-10-07 the project owner corrected reevaluation to retry
a valid original redirected intent before the current redirect target and removed
the application-facing `RouterContinuation`, `redirectContinuation` and
`resumeContinuation` APIs. Their route-lifetime provenance remains internal to
Navigator; no native presentation owner or navigation ABI changed. On 2026-10-07
the project owner further superseded the first-leg typed-result rule with
deferred binding to the original routed destination as specified above.
On 2026-10-07 the project owner also approved the narrow admission correction
for unannotated `NativeRoute` declarations: a broad inferred `Object?` (or
explicit broad `Object?`/`dynamic`) declaration does not reject a narrower
caller type merely because the types differ. The final admitted route's actual
non-null result is checked against the caller's requested type when forwarded.
Concrete declarations retain their pre-native compatibility check; an explicit
`void` declaration is not treated as broad. Automatic redirected-intent retry
uses this same admission rule, including deferred binding only after the final
intended route commits. No native policy, ABI or route ownership changes follow.
This decision extends ADR-0030 while retaining one real route owner for each
route result. Phase 14D implementation began on 2026-10-06 and was approved
COMPLETE by the project owner on 2026-10-07; Phase 14E has not started and
Phase 14 overall remains in progress. The public policy surface remains
experimental as recorded in `SUPPORTED_SURFACE.md`.

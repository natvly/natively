# Phase 14D routing-policy pre-implementation audit

**Date:** 2026-10-06; corrected 2026-10-07. **Status:** architecture accepted by explicit project-owner approval on 2026-10-06; Phase 14D production implementation began on 2026-10-06 and was approved COMPLETE by the project owner on 2026-10-07. The project owner accepted reactive refresh on 2026-10-06 and automatic original-intent reevaluation with public continuation removal on 2026-10-07. Phase 14A, 14B and 14C remain COMPLETE; 14E remains NOT STARTED; Phase 14 overall remains IN PROGRESS. This audit records the accepted contract in [ADR-0031](../adr/0031-router-policy-and-redirect-continuation.md); completion evidence is tracked separately in the [Phase 14D acceptance record](phase_14d_policy_implementation_acceptance.md).

## Repository truth and ownership

The required repository reading, relevant ADR-0023–0030, Phase 14 records, API-fidelity documents, current worktree and Router/Navigator/transaction source were inspected. The worktree was clean at audit start. `RouterDriver.resolve(RouterIntent, RouterSnapshot)` already returns `FutureOr<RouterConfiguration>`; Phase 14C's Navigator currently rejects a `Future`. The built-in matcher already records the matched route ancestry. Navigator alone owns the committed logical stack, route lifetime/result Futures, revision, queue and native settlement. UIKit/Android own presentation and interactive Back. Policy must finish before an accepted configuration enters Navigator's transaction path. A pending guard creates no native view, page, or command and never blocks native Back.

Existing abstractions inspected: `NativeRoute`, `NativeRouteState`, `RouterIntent`, `RouterSnapshot`, `RouterConfiguration`, `RouterDriver`, `NavigatorState`, `NavigationPage`, `NavigationTransactions`, route lifetime/presentation identities, `routerGeneration`, revision, session epoch, and Navigator scope retirement. The public `Route<T>` remains a one-use Navigator lifetime and is not a policy declaration.

## Current official precedent, and what transfers

The observations below describe each system's documented public behavior, not a claim that its internals or complete race semantics should be copied. “Unspecified” means the cited public documentation does not settle that detail.

**Reactive-refresh amendment (accepted 2026-10-06).** The official
[go_router implementation](https://github.com/flutter/packages/blob/main/packages/go_router/lib/src/router.dart)
passes `refreshListenable` to its
[route-information provider](https://github.com/flutter/packages/blob/main/packages/go_router/lib/src/information_provider.dart).
That provider registers `notifyListeners` at construction and removes it in
`dispose`; `GoRouter.refresh()` calls the provider's `notifyListeners` too.
The router reparses the current route information and redirects may run again;
the [official redirection example](https://github.com/flutter/packages/blob/main/packages/go_router/examples/lib/redirection.dart)
uses app-owned `ChangeNotifier` state to trigger a redirect. A GoRouter instance
does not expose a setter that swaps its refresh Listenable; replacement means
a new router/provider and disposal of the old one. The inspected provider
notifies for each incoming signal and does **not** promise coalescing repeated
notifications. Its async redirect parser observes context disposal, while
Flutter Router owns stale asynchronous parse results. These are precedents for
notification-driven reevaluation and listener cleanup, not a transferable
stack, route-result, continuation or exact race/coalescing contract.

Natively already exposes `Listenable`, `ChangeNotifier` and `ValueNotifier`
from `natively_foundation`; `Listenable` is exported through `package:natively`.
`ChangeNotifier` was admitted through the canonical `package:natively`
barrel after the API-fidelity/export audit; Router accepts the existing
public `Listenable` interface. The
built-in Router remains the matcher/policy owner, and each mounted Navigator
using it owns a scoped subscription and sends notifications through the same
reevaluation path as explicit `NavigatorState.reevaluateRoutes()`. Alternative
`RouterDriver` implementations retain the explicit method and need no new
driver method or implicit listener contract. The app owns notifier state and
disposal; native hosts receive only a final admitted transaction.

| Framework / feature | Public API; sync/async; protection and redirect | Ordering, loops, stale work, reevaluation, continuation and operation implications | Useful here / do not copy |
| --- | --- | --- | --- |
| Flutter [go_router redirects](https://pub.dev/documentation/go_router/latest/topics/Redirection-topic.html) and [callback type](https://pub.dev/documentation/go_router/latest/go_router/GoRouterRedirect.html) | Top-level and route-level `redirect`, returning `FutureOr<String?>`; `null` or original path allows. App state can select login. | Top-level policy precedes route-level policy. Redirect limit defaults to 5; the docs do not promise exact-cycle detection. It also documents [refreshListenable](https://pub.dev/documentation/go_router/latest/go_router/GoRouter-class.html), while the redirect guide does not define Natively's operation/result ownership. | Transfer pre-display evaluation and ancestor-aware routing. Do not copy `BuildContext` into a pre-mount async Natively callback, a limit-only loop rule, or go_router's stack semantics. |
| Flutter core [Router](https://api.flutter.dev/flutter/widgets/Router-class.html), [RouterDelegate](https://api.flutter.dev/flutter/widgets/RouterDelegate-class.html), [Navigator.pages](https://api.flutter.dev/flutter/widgets/Navigator/pages.html) | Router parses route information asynchronously and delegates configuration; Navigator reconciles pages. No built-in guard result type. | Router documentation describes discarding stale asynchronous parsing results. Page reconciliation does not assign a policy continuation or change Natively's route-result contract. | Transfer latest-valid-configuration discipline. Do not add a second delegate/stack beside Natively's Navigator. |
| [React Router redirects](https://reactrouter.com/api/utils/redirect) and [race conditions](https://reactrouter.com/explanation/race-conditions) | Loaders/actions can asynchronously return or throw redirect responses; route/data policies can run before rendering. | A newer navigation interrupts the older one, and stale results are ignored; cancellation does not guarantee that a server operation stopped. Its web history and HTTP response model determine push/replace behavior. Explicit redirect cycle and continuation semantics are not specified by these pages. | Transfer latest-request wins and observe-but-ignore late Future errors. Do not copy HTTP responses, browser history, or parallel loader authority. |
| [React Navigation auth flow](https://reactnavigation.org/docs/auth-flow/) | Conditional screen definitions derive availability from app auth state; policy is declarative/reactive. | When availability changes, the navigator removes protected screens and chooses an available route; order affects fallback. Its docs explicitly discourage manual navigation in that auth-flow pattern. Async checks happen in application state; general redirect-cycle and continuation rules are unspecified. | Transfer the idea that application state remains outside Router. Do not replace existing Natively route/result lifetimes with auth-specific conditional stack mutation. |
| [Expo Router protected routes](https://docs.expo.dev/router/advanced/protected/) and [redirects](https://docs.expo.dev/router/reference/redirects/) | `Stack.Protected(guard: ..., redirectTo: ...)` and `Redirect`/imperative replacement are declarative or component-level. | A protected active route can redirect to an anchor/first available route and protected history is removed. Async policy, loop detection, stale result, and original-intent continuation are not fully specified by these pages. | Transfer inherited subtree protection. Do not run a component redirect after an unresolved protected Natively route has been natively presented. |

This comparison favors an explicit, route-local generic policy plus deterministic redirect resolution inside the driver. React Router's stale-result discipline and go_router's pre-display redirect are useful; React Navigation and Expo show that automatic auth-stack replacement is a separate product model, not Natively's already accepted `push`/`go`/`replace` model. No additional framework materially changes that conclusion.

## Existing seam and precise boundary

`FutureOr<RouterConfiguration>` is sufficient for *successful final resolution*. Built-in Router can match, walk the matched ancestry, await guard results, redirect, rematch, and return one final configuration. The driver interface needs no new method or return type. Recursive calls to public `resolve` are unnecessary: they would lose the single request's visited set, chain diagnostics and staleness scope. An alternative driver may resolve asynchronously and must obey the same final-configuration and provenance rules. Policy failures are exceptional outcomes; they must not be represented by an empty hierarchy or a fake location.

The current `RouterConfiguration` lacks redirect provenance. Comparing its final location with the requested location is ambiguous because canonicalization can change a URI without a policy redirect. The accepted contract uses a narrow optional `redirectedFrom` value on the final configuration as the minimum public metadata needed for an alternative driver to report a real redirect. It carries the original canonical `RouterIntent`, not a second stack or executable policy. Navigator validates it against the pending request and retains a private redirected intent only after the redirect target's presenting/reconciling transaction successfully commits and settles, or after a valid no-op admission. This is **not** completion of the target's route-result/`popped` Future. **It is request-resolution metadata only:** it does not affect page compatibility, hierarchy equality, logical/native identity, committed location, `NativeRouteState` or retained route configuration. Direct `/login` and policy-redirected `/login` with equal route configuration are the same hierarchy; provenance alone cannot force native work. ADR-0031 approves this extension to accepted ADR-0030. The accepted `RouterDriver.resolve` signature remains unchanged.

## Public API alternatives and accepted correction

The original audit compared an app-managed nullable redirect callback with a typed
allow/redirect/deny decision plus Navigator-owned continuation. The project owner
accepted the **nullable return type and Navigator-owned continuation together** on
2026-10-06. The two original alternatives are retained here as rejected design
parts, not as current public API choices:

| Design part | Finding | Decision |
| --- | --- | --- |
| `FutureOr<String?>` guard result | `null` allows and a location string redirects; sync and async authoring use the same contract. | **Accepted** as `NativeRoute.guard`. |
| App-managed `next` query parameter | Loses the original push/replace/go intent unless every app reconstructs it; ambiguous result ownership. | Rejected; Navigator owns generic continuation. |
| `RoutePolicyDecision.allow/redirect/deny` | Adds wrappers for common decisions and a normal denial state without an accepted observable requirement. | Rejected by the 2026-10-06 project-owner correction. |

The accepted declaration is:

```dart
typedef RouteGuard = FutureOr<String?> Function(
  NativeRouteState state,
);
```

The existing immutable `NativeRouteState` supplies the candidate location, path
parameters and query parameters directly. It can be constructed before route
content mounts; passing it to an async guard conveys no Element, `BuildContext`,
Navigator lifetime or native ownership. The original `RouterIntent`, committed
`RouterSnapshot`, request generation, revision, route lifetimes and continuation
provenance remain **inside** Router/Navigator for redirected-intent retry, staleness and result
ownership. Application auth or entitlement state comes from the closure's retained
service, not Router-owned state.

```dart
NativeRoute(
  path: '/account',
  guard: (state) => session.isSignedIn ? null : '/login',
  builder: (context, state) => const AccountPage(),
)

NativeRoute(
  path: '/premium',
  guard: (state) async {
    final allowed = await subscription.isActive();
    return allowed ? null : '/upgrade';
  },
  builder: (context, state) => const PremiumPage(),
)

NativeRoute(
  path: '/orders/:id',
  guard: (state) {
    final orderId = state.pathParameters['id']!;
    return session.canAccess(orderId) ? null : '/login';
  },
  builder: (context, state) => OrderPage(id: state.pathParameters['id']!),
)
```

The callback reuses the existing route-state value; a separate public wrapper
would duplicate it without an independent responsibility. The final redirect
target still carries `redirectedFrom` provenance, and Navigator owns the
internal pending original intent after the redirect target commits. A Login page
only changes application state and notifies the Router's `refreshListenable`;
Navigator automatically retries that intent. `Navigator.of(context).reevaluateRoutes()`
provides the same retry path for applications without a Listenable.
An app normally redirects to an allowed destination when access is unavailable.
There is no public `deny()` return or `RouterPolicyFailureReason.denied`. A guard
throw is an exceptional failure, not a third normal decision.

## Accepted policy flow

1. Canonicalize the developer-facing string to `Uri` at the existing boundary. Capture the requesting Navigator scope, session epoch, committed revision, Router generation and original intent *before* calling the driver. Identical pending routed pushes may coalesce by source revision, source lifetime, canonical requested URI and result type before starting duplicate guards.
2. Match the candidate. Evaluate one guard per matched declaration, root to leaf, awaiting each in sequence. Siblings do not inherit one another's policy. A parent's `null` allows evaluation of its child; a parent's redirect short-circuits the child. A route's `NavigationPresentation` is irrelevant to policy, apart from final hierarchy validation.
3. A redirect creates a new candidate URI but keeps the original intent kind. Rematch from the root and evaluate its complete ancestor chain. No redirect candidate is staged, presented or committed. Relative/unsupported/invalid targets fail before native work; query and path values are preserved exactly through canonical URI parsing and explicit redirect construction, not guessed or silently copied.
4. Maintain an internal visited set keyed by `(canonical candidate URI, matched route-definition ancestry identity, original RouterIntentKind)`. Use the exact ADR-0030 canonical matched path and deterministic sorted query-name order, retaining repeated values in their per-name order. Check before guard evaluation; equivalent raw query-name permutations must hit the same cycle key. Self, two-route and longer cycles fail immediately. Also cap non-repeating redirects at 16 hops and distinguish `redirectCycle` from `redirectLimit`; a changing query chain reaches the latter. Report the chain in diagnostics. This is resolution-local data, never route state.
5. `null` through the final guard yields one validated hierarchy; unmatched or malformed redirect, loop, limit or thrown guard leaves committed state/location/results unchanged. Keep ADR-0030's synchronous boundary for malformed developer input and other pre-policy request validation. **After policy evaluation starts**, callback throw, invalid/unmatched redirect, cycle, limit and stale/superseded policy error the returned navigation operation Future identically for synchronous and asynchronous guard outcomes; they must not sometimes throw from the navigation call merely because a guard completed synchronously. Use a typed `RouterPolicyException` with `RouterPolicyFailureReason.invalidRedirect`, `.unmatchedRedirect`, `.redirectCycle` or `.redirectLimit`; preserve a guard's original thrown error and stack for an unexpected callback failure. A third-party driver returning malformed hierarchy/provenance is a configuration error. Stale work completes its request with existing navigation-superseded failure semantics. No `StateError` catch-all or normal `deny()` result.
6. Immediately before accepting the final configuration and again when queued work reaches the transaction head, validate scope/session/generation/source revision and top lifetime. If a native interaction is active, the resolved operation waits in the existing transaction queue; it cannot prepare until native terminal outcome **and release**. A cancelled gesture leaves the captured revision/top current and may admit it; a committed gesture changes revision/top and makes it stale. Only then build the existing Navigator operation. Native settlement remains the sole point of public committed location and removed-route result completion. Native cancellation retains the old committed configuration and results.

`BuildContext` is intentionally absent: the destination Element does not yet exist, and a source context could unmount during `await`. Inherited application state can be read when constructing the guard closure, then supplied through a retained application service. The callback must not use a transient context after an await. This is a Natively-specific deviation from go_router's context-bearing callback.

## Operation, result and redirected-intent contract

| Outcome | Committed state/location | Operation Future and route-result owner |
| --- | --- | --- |
| Allowed `push` | Append final leaf and required new ancestors after native settlement. | The existing `Future<T?>` belongs to the *final new leaf lifetime* and resolves on its eventual pop. Compatible typed `T` is checked before native work. |
| Redirected `push` | Preserve push behavior; append final redirect target, e.g. `/login`, not an unseen `/orders/500`. | The original caller's `Future<T?>` remains privately pending; Login owns only its own route result. After the intended destination commits, the request binds once to that real leaf's result. Compatibility with `T` is checked against the intended final leaf before native preparation. |
| Allowed/redirected `replace` | Replace only the current tail with final target, respecting existing parent compatibility; no intermediate protected route. | The displaced top settles on the first committed redirect transaction. The original caller's `Future<T?>` remains pending until it binds to the committed intended replacement; Login never owns it. An incompatible redirect hierarchy still fails before replacement. |
| Allowed/redirected `go` or reevaluation redirect | Reconcile directly to final exact matched hierarchy. | `Future<void>` completes on final native settlement; removed route lifetimes settle by existing rules exactly once. |
| Callback failure, invalid/unmatched redirect, cycle/limit, superseded or stale before native acceptance | No stack/location change and no route/result lifetime created. | `push`/`replace` result Future or `go` settlement Future completes with the specific error. Late guard completion/error is observed and ignored; no unhandled async error. |
| Native cancellation after policy acceptance | Prior committed stack/location/results persist. | Existing native-cancellation operation outcome applies; no new redirected intent is published. |

This preserves ADR-0030's operation kinds; no redirect silently converts `push` or `replace` into `go`. The **redirect target itself is intentionally committed and public** if policy resolves there; there is no partial hierarchy or protected intermediate route during either atomic transaction. A redirect to an incompatible replacement hierarchy is an error, not an automatic `go`.

**Redirected-intent decision: preserve original operation semantics.** Unconditional `go` after a redirected `push` would collapse `[Home, Product, Login]` to `[Account]`; that silently changes the original call. Navigator internally retains the original canonical URI and `RouterIntentKind`, plus provenance from its *existing* logical stack: retained anchor route-lifetime IDs, redirect-only suffix/target lifetime IDs, scope/epoch and settled revision. URI/kind alone cannot tell which of `[Home, Product, Auth, Login]` is a retained source versus redirect-added ancestry. These IDs are validity evidence, not a second stack or new route identity. On reevaluation, re-run guards using the original intent; validate target and anchor before accepting and again at dequeue. One existing Navigator reconcile transaction compares the redirect-only suffix with the final hierarchy required by the original operation, retains any compatible shared prefix, and replaces only the non-shared suffix. If it commits, removed redirect routes settle once, and retained anchors and compatible shared routes keep identity. If it fails or cancels, no partial desired hierarchy is published; the old committed hierarchy remains. No disposed route is revived.

| Original request | Redirected committed stack | Retried committed stack if policy allows |
| --- | --- | --- |
| `[Home]` + push Account | `[Home, Login]` | `[Home, Account]`; Login removed. |
| `[Home, Product]` + push Account | `[Home, Product, Login]` | `[Home, Product, Account]`; both source lifetimes retained. |
| `[Home, Profile]` + replace Account | `[Home, Login]`; Profile result already settled on first leg | `[Home, Account]`; Profile is never revived. |
| `[Home]` + go Account | `[Login]` | `[Account]`, exact hierarchy. |
| `[Home, Product]` + push nested `/account/settings` | `[Home, Product, Login]` | `[Home, Product, Account, Settings]`; append required unmatched destination ancestry. |
| `[Home, Product]` + push nested destination, redirect `/auth/login` | `[Home, Product, Auth, Login]` | `[Home, Product, Account, Settings]`; remove entire redirect-only ancestry. |

ADR-0030 still rejects a redirected `replace` if the redirect target requires incompatible parents below the replaced tail; a later retry cannot retroactively legalize that first leg. Login (including any redirect-only parents) is a real committed intermediate hierarchy, never a hidden or partially published route. Navigator retains the original intent against its target after the **presenting/reconciling transaction** successfully commits and settles, or after a valid no-op `go` redirect to the already committed same target. Login's route-result/`popped` Future has not completed at that point. A refresh or explicit reevaluation retries the original policy first. An unchanged redirect to Login is a true no-op retaining the same lifetime, State, native presentation, result Future and pending intent; a redirect to MFA changes only the redirect-only suffix and carries the same original intent. A newer explicit navigation, native Back commit, target dismissal, scope retirement or session restart invalidates it. Native Back cancellation does not. Invalid anchor/target or unmatched destination rejects without mutation. Query and path remain in the canonical URI. This is generic internal policy provenance, not login infrastructure.

**Superseded typed-result review:** The following alternatives record the 2026-10-06 first-leg decision, which the project-owner amendment on 2026-10-07 replaced. They are historical analysis, not the current result contract:

| Model | Contract consequence | Decision |
| --- | --- | --- |
| Final redirect leaf owns original result Future | One real route lifetime owns the Future; incompatible requested `T` rejects before presentation. | Superseded. |
| Original protected destination owns/follows the Future | That destination is not yet a route; following a later Account lifetime would migrate the Future across Login/Account or invent a hidden lifetime. | Superseded analysis: a private unbound request can later forward one intended lifetime's result without migration or a hidden route. |
| Separate policy-operation acknowledgement/result | Could report redirect/resume independently of route results, but introduces a second public completion concept and changes the accepted API. | Defer; not admitted by the accepted 14D contract. |
| Admit redirected `go` only, reject every redirected push/replace | Avoids typed mismatch but forbids normal guarded push/replace, despite valid compatible cases. | Too restrictive; not recommended. |

**Accepted 2026-10-07 amendment:** In `pushPath<AccountResult>('/account') → /login`, Login's declared result type is irrelevant to the original caller. Before Account is admitted there is no Account route, Element or native presentation, only a private unbound result request. Successful auth notifies `refreshListenable`; the original intent is retried. Once Account's transaction commits, its real route lifetime owns the route result and the pending caller request forwards that result exactly once. A final Account type mismatch errors the caller before native preparation and leaves Login committed. Dismissing Login or successfully navigating away before admission abandons the request with `null` after settlement; cancelled or failed navigation does not. Initial policy failure errors the original caller, whereas later reevaluation failure errors only the reevaluation operation or reports once to the Zone for reactive refresh, retaining the original pending result. This applies to redirected `replace` as well; its displaced former top settles on the first committed redirect transaction. Intermediate Login-to-MFA redirects keep the same unbound request. No public result plumbing or `Object?` cast is required.

Explicit `reevaluateRoutes()` and Router-scoped `refreshListenable` use one evaluator. A valid pending redirected intent takes precedence and retries its original operation through matching and guards. Without one, the evaluator resolves the currently committed routed location as an ordinary same-driver `go`. Unchanged allow is a true no-op preserving route State/native identity and result Futures; a changed redirect follows ordinary transaction settlement. **A policy error during reevaluation retains the already committed route and valid pending intent.** If the app must remove access, its guard redirects to an allowed destination; returning `null` keeps the current route. This is an accepted intentional product semantic, not an implicit security guarantee. The API works for alternative drivers without a new driver method. There is no re-evaluation of an imperative route lacking a routed location.

Under the accepted amendment, synchronous repeated notifications from one source
coalesce to one reevaluation per Navigator in the same notification turn. Once
policy begins, a later notification supersedes the older async request even
when committed revision/location are unchanged; an explicit navigation or
committed Back also supersedes it. Use the existing request generation,
revision, lifetime, scope and session evidence, not a refresh-specific epoch.
No native command occurs before final policy admission. Listener-triggered
failures are observed through the existing application error channel; manual
calls continue to complete their returned Future. A current async initial
route resolution is superseded and restarted from `defaultLocation` on refresh,
before first presentation. Subscriptions attach to the mounted Navigator,
switch on compatible Router/Listenable update, and detach at replacement,
retirement, disposal, hot restart and teardown. When Login is a redirect target,
refresh retries the original protected intent first, even if Login has its own
guard. Directly opened Login reevaluates its own guard. An unchanged retry or
policy failure does not expire the internal intent merely because request
generation advanced; revision, lifetime, scope and session evidence still
applies. Committed native Back or explicit navigation invalidates it.

## Async race and staleness matrix

Pending guard Futures are not physically cancellable in Dart. The owner observes their eventual value/error and rejects stale results. In every stale case below: no stale native command, no stale stack/location/result mutation, and the stale request Future completes with a navigation-superseded error. The currently authoritative operation alone may settle. A previously committed route-result Future remains owned by its route lifetime.

| Race | Authoritative request and invalidating evidence |
| --- | --- |
| A awaits; later B starts; A completes after B | B wins in the same Navigator scope; captured `routerGeneration` differs. Coalesced identical request is the same A, not a new B. |
| A awaits; native Back commits; A completes | Native Back wins; committed revision and top lifetime changed. Back is never blocked by policy. |
| A awaits; native Back gesture begins; A resolves before terminal outcome | A can enter the existing Navigator operation queue but cannot prepare over the active native transaction. After terminal **and release**, revalidate the pre-await scope/epoch/generation/revision/top. Cancel may leave A valid; commit makes A stale. |
| A awaits; current top changes by push/pop/replace | New top lifetime and/or committed revision differs; A is stale. |
| A redirects to async B guard; C starts | C's newer generation wins; the entire A→B resolution is stale. |
| A awaits; hot restart/session reset | Captured session epoch differs; stale completion ignored. |
| A awaits; owning Navigator retires | Scope identity/mounted and retirement state fail; descendant-first retirement remains authoritative. |
| A awaits in one independent Navigator; another independent Navigator navigates | A remains valid if its own scope/revision/epoch is unchanged; no global generation. |
| A awaits in nested Navigator; parent navigation removes its route | Parent retirement invalidates child scope; child cannot publish after parent release. |
| Pending redirected intent exists; explicit newer navigation; refresh occurs | Newer request invalidates the pending intent; refresh evaluates the newly committed location rather than retrying the old destination. |
| Guard Future throws after stale | Error is consumed by the stale resolution and ignored for navigation; stale request Future has a deterministic superseded error. |

The existing generation, committed revision, top route lifetime, scope identity and session epoch distinguish these cases; no policy/guard/redirect generation is justified. `NavigationTransactions.startNative` installs the accepted gesture as `_active` before terminal outcome; `_schedule` does not start another transaction while `_active` exists, and `_release` resumes the queue. The existing transaction's *pre-await* source revision/top must be carried into the queued operation and rechecked at dequeue; merely capturing `sourceRevision` when the policy finishes would miss a still-active gesture that later commits. `replaceTail` currently lacks a Router generation argument, so 14D implementation must carry the captured request identity through that existing operation path rather than adding another queue. This is a concrete implementation requirement, not a new architectural owner. A native Back cancellation with no committed revision change leaves an awaiting guard eligible if its scope/top/generation still match; the platform owns the gesture throughout.

## Initial location, third-party drivers and Phase 14E seam

`NativeApp.router` still takes only `router:` and builds one `Navigator` with an empty initial-route factory. The current `NavigatorState._mounted` runs **after** the `_NavigationContainerElement` mounts and `NavigationMountedHost` creates `NavigationTransactions` from its native ID and session epoch; this does not claim that the container is already committed as a native node. `_mounted` synchronously resolves `router.defaultLocation` and queues initial `reconcile`. Before that first settlement, the mounted Navigator has an empty committed list, revision zero and a container with no presentation children. This is legal as a temporary startup state in the current transaction/mount model. It is **not** a legal final `RouterConfiguration`, which requires a nonempty hierarchy and valid base page. Phase 14D extends this existing NavigatorState startup request to await policy; `NativeApp` does not become a navigation authority.

NavigatorState captures its mounted scope, `NavigationTransactions` identity, native session epoch, Router generation, revision zero and the canonical default-location intent **before** awaiting. Hot restart/native-host session reset recreates the scope/epoch and invalidates the pending Future; late completion or error is observed without native work. Retirement likewise invalidates it. On success, Navigator validates the final hierarchy and `redirectedFrom` against that exact initial intent, then queues only the final configuration for the existing first transaction. The original intent is retained internally against the actual redirect target after its presenting transaction commits; this does not wait for its route-result Future. A later refresh retries the original default-location intent. There is no provisional protected page, hidden loading route, fake root or second stack. On a current policy failure, the awaited error and its stack are sent exactly once to the captured application Zone's uncaught-error handler; the Navigator remains mounted with no committed route, and no silent fallback to `/` occurs. The current synchronous `_mounted` path must add an explicit async error observer in 14D; that is within existing Navigator ownership, not a new composition boundary. The final hierarchy must still include a valid page presenter before modal/sheet presentation. The accepted Phase 14B native paths remain unchanged.

An alternative `RouterDriver` owns its own matching/policy implementation. The same public `RouterIntent`, `RouterSnapshot`, `FutureOr<RouterConfiguration>`, optional redirect provenance and `NavigatorState.reevaluateRoutes()` suffice; it must not import built-in matcher internals or understand Navigator's internal pending-intent value. Navigator enforces staleness and validates final configuration identically for built-in and alternative drivers. The future Phase 14E ingress path can canonicalize a platform URI into the same `RouterIntent` and use this pipeline. Delivery identity, cold/warm ingress, restoration and source-specific policy are **14E follow-ups**, not 14D work. Cold-start loading/error UX also requires separate app-level design if desired.

## Public API fidelity and minimum abstractions

Pinned compatibility target: Flutter 3.47.2 / Dart 3.13.2 (repository `COMPATIBILITY_BASELINE.md`). Flutter core `Router`, `Navigator` and `Route` do not expose this policy API. go_router uses `redirect`/`GoRouterState` and `refreshListenable`; React Navigation and Expo use protected-screen declarations. The accepted `guard`, `RouteGuard`, `RouterPolicyException` and `reevaluateRoutes` are intentionally **Natively-specific**, experimental names/semantics; the accepted `refreshListenable` name deliberately follows go_router but its scoped lifetime/result semantics remain Natively's. `RouterContinuation`, `redirectContinuation` and `resumeContinuation` were removed from the public proposal by the 2026-10-07 project-owner correction. The Phase 14D API-fidelity review is recorded in [the navigation API audit](phase_14_api_audit.md#phase-14d-policy-api-audit-2026-10-07). The existing immutable `NativeRouteState` serves both route builders and pre-mount guards without acquiring Element, Navigator or native ownership. `State<T>`, `Route<T>`, `NativePageRoute<T>`, `Router`, `Navigator` and `NavigatorState` are not renamed. `RoutePolicyDecision`, `Redirect`, `Allow`, `Deny`, `NavigationDecision`, `RouterPolicy` and bare `Continuation` were considered; the accepted nullable guard return avoids normal-decision wrappers. No public `BuildContext` parameter is admitted for guard.

Existing abstractions inspected: the public route declaration, immutable match state, driver/configuration/intent/snapshot and Navigator transaction/lifetime model listed above. Observable new requirement: represent pre-presentation allow/redirect results, redirect provenance for third-party drivers, and an expiring original intent without giving Router a route lifetime. `NativeRouteState` already supplies immutable candidate inputs; a wrapper has no separate responsibility. Existing abstractions cannot distinguish a real redirect from URI normalization. The original intent and committed snapshot remain internal to the policy pipeline. Minimum public additions: one nullable-string route guard and policy exception, one optional provenance field on final configuration, `refreshListenable`, and explicit `reevaluateRoutes()`; the pending redirected intent is internal. There is **no** new logical stack, native callback, ABI, policy queue, native guard or platform-specific policy type.

Ownership analysis: Dart Router/driver owns interpretation and policy; Dart Navigator owns request validity, lifetime/result, queue, revision and redirected-intent validity; native platforms own presentation/Back. Platform requirement: while Dart policy awaits, genuine native Back must remain active, and no protected native view may be published. Existing ownership is sufficient; this decision only connects asynchronous final resolution to the established Navigator transaction entry.

Matching already retains the chosen ancestry, so one policy pass costs O(depth) after existing matching (which may inspect competing route definitions); it need not scan the whole route tree again to find parents. Each redirect rematches, for at most 16 hops. Visited-set lookup is expected O(1) per candidate; reevaluation costs one ordinary match/guard pass if no redirect. No cache or global route scan is proposed.

## Proposed acceptance matrix (before implementation)

| Area | Required proof |
| --- | --- |
| Basic | Unguarded, synchronous and asynchronous `null` allow/string redirect; parent-only, child-only, both; parent-before-child and short circuit; sibling isolation; page/modal/sheet policy independence with valid presenter. |
| Redirect | One/multi-hop, self/two-route/longer cycles, equivalent query-name permutations share a cycle key, repeated values retain per-name order, changing-query depth limit, malformed/unmatched target, rematched ancestor policies, no intermediate partially committed hierarchy. Direct and redirected identical `/login` are a no-op without provenance-driven native work. |
| Async | Allow, redirect, callback failure, A-after-B, native Back while awaiting, **policy completes during active native gesture then cancel/commit**, top change, async redirect chain interrupted, startup success/failure, hot restart, retirement, independent nested scopes, parent removal. |
| Redirected intent | Original push/replace/go stack intent and six modeled source/redirect hierarchy shapes; internal retained-anchor and redirect-suffix lifetime provenance; intent retained after redirect transaction commit while Login's result Future is still pending, or after valid no-op admission; guards re-run on refresh/manual reevaluation; same target true no-op; changed intermediate redirect retains original intent; invalidated by newer navigation/Back/dismissal/restart/retirement; invalid target rejects before native preparation. |
| Results | Guarded/redirected/superseded/error `push` and `replace`; synchronous and asynchronous policy throw/invalid or unmatched redirect/cycle/limit/stale outcomes all error the operation Future after policy starts, while pre-policy validation retains ADR-0030's synchronous boundary. Redirect Login's result type is irrelevant to an original typed Account request: that request stays unbound until Account commits, then forwards Account's normal result. Initial policy failure errors the caller; later retry failure preserves it; final intended-leaf type mismatch fails before native preparation. Dismissal or successful departure before admission completes it with null, while native cancellation retains it. Also prove allowed/redirected/error `go`, removed-route settlement exactly once and stale async request completion exactly once. |
| Reevaluation | Still allowed no-op with same State/native identity/result owner; allow→redirect; policy error retains committed route; explicit redirect evicts when required; repeated identical calls; concurrent newer intent; alternative driver. |
| Reactive refresh — accepted amendment | Optional public `Router.refreshListenable`; null/allow is a true no-op retaining source Route, State, native instance and result Future; redirect uses ordinary Navigator `go` reconciliation; multiple synchronous notifications coalesce to one attempt; later notification supersedes older async guard; explicit navigation and native Back supersede pending refresh; independent Navigators/listenables remain isolated; no native command while guard awaits. |
| Refresh lifecycle — accepted amendment | Router replacement unsubscribes the old Listenable; new Listenable becomes active after compatible update; retirement/disposal/NativeApp replacement/hot restart/session teardown detach or reject old callbacks; notification during async initial resolution uses latest state before first presentation; listener policy failure retains committed route and reports once. |
| Refresh convergence — corrected 2026-10-07 | Manual `reevaluateRoutes()` and Listenable notification use one policy path; valid pending original intent takes priority over Login's own guard. Still-blocked original with the same Login target is a true no-op; Login→MFA retains the original intent; allowed original resumes automatically. Without pending intent, direct Login reevaluates its own policy. |
| Ownership | No native command or protected route while policy awaits; native Back remains native; one logical stack/transaction/revision; no new ABI or platform policy path. |
| Extension | Minimal alternative public driver asynchronously resolves, redirects with provenance, reports policy errors, and participates in Navigator staleness, reevaluation and private redirected-intent retry using only public API. |
| Runtime | Dart unit/race/property tests plus real iOS and Android navigation/presentation/back smoke and permanent Phase 14 gate; exact acceptance proof to be written before implementation. |

The project owner explicitly approved ADR-0031 on 2026-10-06, including the operation-Future error boundary and the distinction between redirect transaction settlement and redirect route-result completion. On 2026-10-06 the project owner corrected the public guard contract to nullable-string allow/redirect, removed the typed decision/ordinary denial API, and then corrected the callback parameter to the existing `NativeRouteState` instead of a wrapper. The final accepted guard signature is `FutureOr<String?> Function(NativeRouteState)`. On 2026-10-06 the project owner explicitly accepted the `refreshListenable` amendment, and production implementation resumed. On 2026-10-07 the project owner corrected reevaluation to retry the original redirected intent automatically and removed the public continuation token/getter/resume method. The same day's later amendment superseded the first-leg typed-result rule with private deferred binding to the intended route. Internal operation-preserving provenance remains unchanged. Phase 14D was approved COMPLETE by the project owner on 2026-10-07; Phase 14E remains NOT STARTED and Phase 14 overall IN PROGRESS.

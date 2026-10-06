# Phase 14D routing-policy pre-implementation audit

**Date:** 2026-10-06. **Status:** architecture proposal only; project-owner approval pending. Phase 14A, 14B and 14C remain complete; 14D and 14E remain not started; Phase 14 overall remains in progress. This audit does not authorise implementation. The proposed public-contract delta is [ADR-0031](../adr/0031-router-policy-and-redirect-continuation.md), not an amendment silently applied to accepted ADR-0030.

## Repository truth and ownership

The required repository reading, relevant ADR-0023–0030, Phase 14 records, API-fidelity documents, current worktree and Router/Navigator/transaction source were inspected. The worktree was clean at audit start. `RouterDriver.resolve(RouterIntent, RouterSnapshot)` already returns `FutureOr<RouterConfiguration>`; Phase 14C's Navigator currently rejects a `Future`. The built-in matcher already records the matched route ancestry. Navigator alone owns the committed logical stack, route lifetime/result Futures, revision, queue and native settlement. UIKit/Android own presentation and interactive Back. Policy must finish before an accepted configuration enters Navigator's transaction path. A pending guard creates no native view, page, or command and never blocks native Back.

Existing abstractions inspected: `NativeRoute`, `NativeRouteState`, `RouterIntent`, `RouterSnapshot`, `RouterConfiguration`, `RouterDriver`, `NavigatorState`, `NavigationPage`, `NavigationTransactions`, route lifetime/presentation identities, `routerGeneration`, revision, session epoch, and Navigator scope retirement. The public `Route<T>` remains a one-use Navigator lifetime and is not a policy declaration.

## Current official precedent, and what transfers

The observations below describe each system's documented public behavior, not a claim that its internals or complete race semantics should be copied. “Unspecified” means the cited public documentation does not settle that detail.

| Framework / feature | Public API; sync/async; protection and redirect | Ordering, loops, stale work, reevaluation, continuation and operation implications | Useful here / do not copy |
| --- | --- | --- | --- |
| Flutter [go_router redirects](https://pub.dev/documentation/go_router/latest/topics/Redirection-topic.html) and [callback type](https://pub.dev/documentation/go_router/latest/go_router/GoRouterRedirect.html) | Top-level and route-level `redirect`, returning `FutureOr<String?>`; `null` or original path allows. App state can select login. | Top-level policy precedes route-level policy. Redirect limit defaults to 5; the docs do not promise exact-cycle detection. It also documents [refreshListenable](https://pub.dev/documentation/go_router/latest/go_router/GoRouter-class.html), while the redirect guide does not define Natively's operation/result ownership. | Transfer pre-display evaluation and ancestor-aware routing. Do not copy `BuildContext` into a pre-mount async Natively callback, a limit-only loop rule, or go_router's stack semantics. |
| Flutter core [Router](https://api.flutter.dev/flutter/widgets/Router-class.html), [RouterDelegate](https://api.flutter.dev/flutter/widgets/RouterDelegate-class.html), [Navigator.pages](https://api.flutter.dev/flutter/widgets/Navigator/pages.html) | Router parses route information asynchronously and delegates configuration; Navigator reconciles pages. No built-in guard result type. | Router documentation describes discarding stale asynchronous parsing results. Page reconciliation does not assign a policy continuation or change Natively's route-result contract. | Transfer latest-valid-configuration discipline. Do not add a second delegate/stack beside Natively's Navigator. |
| [React Router redirects](https://reactrouter.com/api/utils/redirect) and [race conditions](https://reactrouter.com/explanation/race-conditions) | Loaders/actions can asynchronously return or throw redirect responses; route/data policies can run before rendering. | A newer navigation interrupts the older one, and stale results are ignored; cancellation does not guarantee that a server operation stopped. Its web history and HTTP response model determine push/replace behavior. Explicit redirect cycle and continuation semantics are not specified by these pages. | Transfer latest-request wins and observe-but-ignore late Future errors. Do not copy HTTP responses, browser history, or parallel loader authority. |
| [React Navigation auth flow](https://reactnavigation.org/docs/auth-flow/) | Conditional screen definitions derive availability from app auth state; policy is declarative/reactive. | When availability changes, the navigator removes protected screens and chooses an available route; order affects fallback. Its docs explicitly discourage manual navigation in that auth-flow pattern. Async checks happen in application state; general redirect-cycle and continuation rules are unspecified. | Transfer the idea that application state remains outside Router. Do not replace existing Natively route/result lifetimes with auth-specific conditional stack mutation. |
| [Expo Router protected routes](https://docs.expo.dev/router/advanced/protected/) and [redirects](https://docs.expo.dev/router/reference/redirects/) | `Stack.Protected(guard: ..., redirectTo: ...)` and `Redirect`/imperative replacement are declarative or component-level. | A protected active route can redirect to an anchor/first available route and protected history is removed. Async policy, loop detection, stale result, and original-intent continuation are not fully specified by these pages. | Transfer inherited subtree protection. Do not run a component redirect after an unresolved protected Natively route has been natively presented. |

This comparison favors an explicit, route-local generic policy plus deterministic redirect resolution inside the driver. React Router's stale-result discipline and go_router's pre-display redirect are useful; React Navigation and Expo show that automatic auth-stack replacement is a separate product model, not Natively's already accepted `push`/`go`/`replace` model. No additional framework materially changes that conclusion.

## Existing seam and precise boundary

`FutureOr<RouterConfiguration>` is sufficient for *successful final resolution*. Built-in Router can match, walk the matched ancestry, await decisions, redirect, rematch, and return one final configuration. The driver interface needs no new method or return type. Recursive calls to public `resolve` are unnecessary: they would lose the single request's visited set, chain diagnostics and staleness scope. An alternative driver may resolve asynchronously and must obey the same final-configuration and provenance rules. Denial and failure are exceptional outcomes; they must not be represented by an empty hierarchy or a fake location.

The current `RouterConfiguration` lacks redirect provenance. Comparing its final location with the requested location is ambiguous because canonicalization can change a URI without a policy redirect. If the product admits a generic continuation, a narrow optional `redirectedFrom` value on the final configuration is the minimum public metadata needed for an alternative driver to report a real redirect. It carries the original canonical `RouterIntent`, not a second stack or executable policy. Navigator validates it against the pending request and creates a continuation only after final redirect settlement or a valid no-op admission. **It is request-resolution metadata only:** it does not affect page compatibility, hierarchy equality, logical/native identity, committed location, `NativeRouteState` or retained route configuration. Direct `/login` and policy-redirected `/login` with equal route configuration are the same hierarchy; provenance alone cannot force native work. This is a proposed change to accepted ADR-0030, so ADR-0031 requires approval before code. No change to the accepted `RouterDriver.resolve` signature is proposed.

## Two credible public designs

Both sketches below are *proposals*, not existing APIs. The app state is captured by callback closures; Router stores no auth, entitlement, permission, onboarding or feature state.

### Option A: nullable redirect callbacks, app-owned return path

Proposed shape: `NativeRoute.redirect: FutureOr<String?> Function(RoutePolicyContext)`. Returning `null` allows; returning a path redirects; denial requires throwing a documented exception. `Navigator.of(context).reevaluateRoutes()` explicitly re-resolves the current routed location. The app stores an intended path itself.

```dart
// A. Synchronous protection.
NativeRoute(path: '/account', redirect: (r) => session.signedIn ? null : '/login', builder: accountBuilder);
// B. Async entitlement.
NativeRoute(path: '/premium', redirect: (r) async => await plans.allowed() ? null : '/upgrade', builder: premiumBuilder);
// C. Protected subtree.
NativeRoute(path: '/account', redirect: (r) => session.signedIn ? null : '/login', builder: accountBuilder,
  routes: [NativeRoute(path: 'billing', builder: billingBuilder)]);
// D. App-managed destination after login.
NativeRoute(path: '/orders/:id', redirect: (r) => session.signedIn ? null : '/login?next=${Uri.encodeComponent(r.intent.location.toString())}', builder: orderBuilder);
// In LoginPage after success: Navigator.of(context).goPath(validatedNext);
// E. Explicit reevaluation after sign-out.
await Navigator.of(context).reevaluateRoutes();
```

This is small and familiar, and third-party drivers can return a final configuration. It is weak for generic denial and continuation: a query parameter becomes app-controlled redirect state, the original operation kind is lost unless the app separately retains it, and route result ownership must be inferred. It is not recommended for the requested generic contract.

### Option B: typed guard decision and Navigator-owned continuation — recommended

Proposed shape: one optional `RouteGuard` per `NativeRoute`; `FutureOr<RoutePolicyDecision> Function(RoutePolicyContext)`. The immutable context contains `originalIntent`, current candidate's `NativeRouteState`, and committed `RouterSnapshot`; no `BuildContext`. `RoutePolicyDecision.allow()`, `.redirect(String location)`, and `.deny()` are distinct. A guard may call an injected application service captured by its closure. `NavigatorState.reevaluateRoutes()` explicitly requests policy reevaluation. A settled redirect can expose one `RouterContinuation` from the active redirect target; `resumeContinuation(token)` re-runs policy and preserves the original push/go/replace stack intent in one new transaction.

```dart
// A. Synchronous protection.
NativeRoute(path: '/account', guard: (r) => session.signedIn
    ? RoutePolicyDecision.allow() : RoutePolicyDecision.redirect('/login'), builder: accountBuilder);
// B. Async entitlement.
NativeRoute(path: '/premium', guard: (r) async => await plans.allowed()
    ? RoutePolicyDecision.allow() : RoutePolicyDecision.redirect('/upgrade'), builder: premiumBuilder);
// C. Protected subtree; parent guard runs for /account/billing.
NativeRoute(path: '/account', guard: accountGuard, builder: accountBuilder,
  routes: [NativeRoute(path: 'billing', builder: billingBuilder)]);
// D. Generic continuation after successful login.
final saved = Navigator.of(context).redirectContinuation;
if (saved != null) await Navigator.of(context).resumeContinuation(saved);
// E. Explicit reevaluation after sign-out.
session.signOut();
await Navigator.of(context).reevaluateRoutes();
```

Option B adds two decision values and one immutable callback context, plus narrow redirect provenance/continuation. It is more type-safe and testable; explicit denial avoids treating expected policy rejection as an arbitrary thrown error. Async staleness remains Navigator-owned. An alternative public `RouterDriver` can return final configurations and provenance without importing internal matching code. It costs more API surface than A, but avoids an auth-specific URL protocol and an ambiguous result Future.

| Criterion | Option A | Option B |
| --- | --- | --- |
| Readability and minimality | Familiar nullable path callback and fewer types; denial/continuation must be explained outside the type. | A few explicit values; allow, redirect and deny are visible at the call site. |
| Type safety and testability | Redirect path is typed, denial is an exception, return path is app protocol. | Decision variants, context and token can be tested independently; URI validation remains at the existing boundary. |
| Async and stale-result safety | Existing Navigator identities can reject stale final configurations. | Same identities; no policy-owned queue or generation. |
| Alternative driver | Can resolve final hierarchy, but cannot unambiguously report redirect to Navigator. | Uses optional final-configuration provenance and the unchanged driver method. |
| Extra framework machinery | Least code, but every app needs its own continuation/denial convention. | One decision/context/continuation contract; no native or second-stack machinery. |

## Proposed exact policy flow

1. Canonicalize the developer-facing string to `Uri` at the existing boundary. Capture the requesting Navigator scope, session epoch, committed revision, Router generation and original intent *before* calling the driver. Identical pending routed pushes may coalesce by source revision, source lifetime, canonical requested URI and result type before starting duplicate guards.
2. Match the candidate. Evaluate one guard per matched declaration, root to leaf, awaiting each in sequence. Siblings do not inherit one another's policy. Parent allow precedes child decision. Parent redirect/deny short-circuits the child. A route's `NavigationPresentation` is irrelevant to policy, apart from final hierarchy validation.
3. A redirect creates a new candidate URI but keeps the original intent kind. Rematch from the root and evaluate its complete ancestor chain. No redirect candidate is staged, presented or committed. Relative/unsupported/invalid targets fail before native work; query and path values are preserved exactly through canonical URI parsing and explicit redirect construction, not guessed or silently copied.
4. Maintain an internal visited set keyed by `(canonical candidate URI, matched route-definition ancestry identity, original RouterIntentKind)`. Use the exact ADR-0030 canonical matched path and deterministic sorted query-name order, retaining repeated values in their per-name order. Check before guard evaluation; equivalent raw query-name permutations must hit the same cycle key. Self, two-route and longer cycles fail immediately. Also cap non-repeating redirects at 16 hops and distinguish `redirectCycle` from `redirectLimit`; a changing query chain reaches the latter. Report the chain in diagnostics. This is resolution-local data, never route state.
5. `allow` yields one validated final hierarchy; `deny`, unmatched target, malformed target, loop, limit or thrown guard leaves committed state/location/results unchanged. Use a typed `RouterPolicyException` with `RouterPolicyFailureReason.denied`, `.invalidRedirect`, `.unmatchedRedirect`, `.redirectCycle` or `.redirectLimit`; preserve a guard's original thrown error and stack for an unexpected callback failure. A third-party driver returning malformed hierarchy/provenance is a configuration error. Stale work completes its request with existing navigation-superseded failure semantics, not a policy denial. No `StateError` catch-all.
6. Immediately before accepting the final configuration and again when queued work reaches the transaction head, validate scope/session/generation/source revision and top lifetime. If a native interaction is active, the resolved operation waits in the existing transaction queue; it cannot prepare until native terminal outcome **and release**. A cancelled gesture leaves the captured revision/top current and may admit it; a committed gesture changes revision/top and makes it stale. Only then build the existing Navigator operation. Native settlement remains the sole point of public committed location and removed-route result completion. Native cancellation retains the old committed configuration and results.

`BuildContext` is intentionally absent: the destination Element does not yet exist, and a source context could unmount during `await`. Inherited application state can be read when constructing the guard closure, then supplied through a retained application service. The callback must not use a transient context after an await. This is a Natively-specific deviation from go_router's context-bearing callback.

## Operation, result and continuation contract

| Outcome | Committed state/location | Operation Future and route-result owner |
| --- | --- | --- |
| Allowed `push` | Append final leaf and required new ancestors after native settlement. | The existing `Future<T?>` belongs to the *final new leaf lifetime* and resolves on its eventual pop. Compatible typed `T` is checked before native work. |
| Redirected `push` | Preserve push behavior; append final redirect target, e.g. `/login`, not an unseen `/orders/500`. | The returned `Future<T?>` belongs to that redirect target leaf, not the original protected route or the complete policy request. A mismatched requested `T` fails before presentation. There is no transparent typed-result bridge to the requested destination. |
| Allowed/redirected `replace` | Replace only the current tail with final target, respecting existing parent compatibility; no intermediate protected route. | The `Future<T?>` belongs to the final replacement leaf. Incompatible redirect hierarchy/type fails before replacement, leaving current route intact. |
| Allowed/redirected `go` or reevaluation redirect | Reconcile directly to final exact matched hierarchy. | `Future<void>` completes on final native settlement; removed route lifetimes settle by existing rules exactly once. |
| Denied, callback failure, invalid/unmatched redirect, cycle/limit, superseded or stale before native acceptance | No stack/location change and no route/result lifetime created. | `push`/`replace` result Future or `go` settlement Future completes with the specific rejection/error. Late guard completion/error is observed and ignored; no unhandled async error. |
| Native cancellation after policy acceptance | Prior committed stack/location/results persist. | Existing native-cancellation operation outcome applies; no redirect continuation is published. |

This preserves ADR-0030's operation kinds; no redirect silently converts `push` or `replace` into `go`. The **redirect target itself is intentionally committed and public** if policy resolves there; there is no partial hierarchy or protected intermediate route during either atomic transaction. A redirect to an incompatible replacement hierarchy is an error, not an automatic `go`.

**Continuation decision: preserve original operation semantics (option B).** Unconditional `go` after a redirected `push` would collapse `[Home, Product, Login]` to `[Account]`; that silently changes the original call. The public token retains the original canonical URI and `RouterIntentKind`. Navigator additionally needs internal provenance from its *existing* logical stack: the retained anchor route-lifetime IDs, the redirect-only suffix/target lifetime IDs, scope/epoch and settled revision. URI/kind alone cannot tell which of `[Home, Product, Auth, Login]` is a retained source versus redirect-added ancestry. These IDs are validity evidence, not a second stack or new route identity. At resume, re-run guards using the original intent; validate the target and anchor before accepting and again at dequeue. One existing Navigator reconcile transaction compares the redirect-only suffix with the final hierarchy required by the original operation, retains any compatible shared prefix, and replaces only the non-shared suffix. If it commits, removed redirect routes settle once, and retained anchors and compatible shared routes keep identity. If it fails or cancels, no partial desired hierarchy is published; the old committed hierarchy remains. No disposed route is revived.

| Original request | Redirected committed stack | Resumed committed stack if policy allows |
| --- | --- | --- |
| `[Home]` + push Account | `[Home, Login]` | `[Home, Account]`; Login removed. |
| `[Home, Product]` + push Account | `[Home, Product, Login]` | `[Home, Product, Account]`; both source lifetimes retained. |
| `[Home, Profile]` + replace Account | `[Home, Login]`; Profile result already settled on first leg | `[Home, Account]`; Profile is never revived. |
| `[Home]` + go Account | `[Login]` | `[Account]`, exact hierarchy. |
| `[Home, Product]` + push nested `/account/settings` | `[Home, Product, Login]` | `[Home, Product, Account, Settings]`; append required unmatched destination ancestry. |
| `[Home, Product]` + push nested destination, redirect `/auth/login` | `[Home, Product, Auth, Login]` | `[Home, Product, Account, Settings]`; remove entire redirect-only ancestry. |

ADR-0030 still rejects a redirected `replace` if the redirect target requires incompatible parents below the replaced tail; resume cannot retroactively legalize that first leg. Login (including any redirect-only parents) is a real committed intermediate hierarchy, never a hidden or partially published route. The token is attached to its target after settlement, or after a valid no-op `go` redirect to the already committed same target. It is read-only and single-use; resume consumes it for one attempt. A newer explicit navigation, native Back commit, target dismissal, scope retirement or session restart invalidates it. Native Back cancellation does not. Invalid anchor/target or unmatched resumed destination rejects without mutation. An app may ignore the token; it expires with its target lifetime. Query and path remain in the canonical URI. This is generic policy continuation, not login infrastructure.

**Typed result decision:** retain ADR-0030's one-real-route result ownership and intentionally reject an incompatible redirected `push` or `replace` *before* native work. The viable models were compared explicitly:

| Model | Contract consequence | Decision |
| --- | --- | --- |
| Final redirect leaf owns original result Future | One real route lifetime owns the Future; incompatible requested `T` rejects before presentation. | **Proposed narrow rule.** |
| Original protected destination owns/follows the Future | That destination is not yet a route; following a later Account lifetime would migrate the Future across Login/Account or invent a hidden lifetime. | Reject under ADR-0030. |
| Separate policy-operation acknowledgement/result | Could report redirect/resume independently of route results, but introduces a second public completion concept and changes the accepted API. | Defer; not admitted by 14D proposal. |
| Admit redirected `go` only, reject every redirected push/replace | Avoids typed mismatch but forbids normal guarded push/replace, despite valid compatible cases. | Too restrictive; not recommended. |

In `pushPath<AccountResult>('/account') → /login`, if Login's declared result type is incompatible with `AccountResult`, no Login is shown and the call errors. If compatible, the original Future belongs to Login; successful auth can update app state and invoke `resumeContinuation`, but the original Future completes only after the resumed transaction removes Login (normally with `null`), not when auth succeeds and never with Account's later result. If Login is dismissed without resume, its dismissal result completes the Future. The new Account route has its own lifetime/result; `resumeContinuation` returns `Future<void>` for its transaction settlement, not that route's result. An app requiring `AccountResult` must use an explicit separately typed post-auth navigation; a redirected push is not transparent. Using `Object?` does not restore transparent Account results and is not the answer to the type conflict.

Explicit `reevaluateRoutes()` is a new `go` resolution of the currently committed routed location through the *same* driver. Unchanged allow is a true no-op preserving route State/native identity and result Futures; redirect follows ordinary final go settlement. **Deny during reevaluation retains the already committed route:** denial names no replacement destination and does not evict it. If the app must remove access, its policy redirects to an allowed destination. This is an intentional product semantic for approval, not an implicit security guarantee. Other errors also retain the old route. The app calls it when its own policy state changes; Router has no global listener. Repeated identical reevaluations against the same revision may share one pending resolution; a distinct later request supersedes it. The API works for alternative drivers without a new driver method. There is no re-evaluation of an imperative route lacking a routed location.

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
| Continuation exists; explicit newer navigation; resume attempted | Newer request invalidates token; resume rejects before driver/native work. |
| Guard Future throws after stale | Error is consumed by the stale resolution and ignored for navigation; stale request Future has a deterministic superseded error. |

The existing generation, committed revision, top route lifetime, scope identity and session epoch distinguish these cases; no policy/guard/redirect generation is justified. `NavigationTransactions.startNative` installs the accepted gesture as `_active` before terminal outcome; `_schedule` does not start another transaction while `_active` exists, and `_release` resumes the queue. The existing transaction's *pre-await* source revision/top must be carried into the queued operation and rechecked at dequeue; merely capturing `sourceRevision` when the policy finishes would miss a still-active gesture that later commits. `replaceTail` currently lacks a Router generation argument, so 14D implementation must carry the captured request identity through that existing operation path rather than adding another queue. This is a concrete implementation requirement, not a new architectural owner. A native Back cancellation with no committed revision change leaves an awaiting guard eligible if its scope/top/generation still match; the platform owns the gesture throughout.

## Initial location, third-party drivers and Phase 14E seam

`NativeApp.router` still takes only `router:` and builds one `Navigator` with an empty initial-route factory. The current `NavigatorState._mounted` runs **after** the `_NavigationContainerElement` mounts and `NavigationMountedHost` creates `NavigationTransactions` from its native ID and session epoch; this does not claim that the container is already committed as a native node. `_mounted` synchronously resolves `router.defaultLocation` and queues initial `reconcile`. Before that first settlement, the mounted Navigator has an empty committed list, revision zero and a container with no presentation children. This is legal as a temporary startup state in the current transaction/mount model. It is **not** a legal final `RouterConfiguration`, which requires a nonempty hierarchy and valid base page. Phase 14D extends this existing NavigatorState startup request to await policy; `NativeApp` does not become a navigation authority.

NavigatorState captures its mounted scope, `NavigationTransactions` identity, native session epoch, Router generation, revision zero and the canonical default-location intent **before** awaiting. Hot restart/native-host session reset recreates the scope/epoch and invalidates the pending Future; late completion or error is observed without native work. Retirement likewise invalidates it. On success, Navigator validates the final hierarchy and `redirectedFrom` against that exact initial intent, then queues only the final configuration for the existing first transaction. The token is attached to the actual redirect target after settlement; there is no provisional protected page, hidden loading route, fake root or second stack. On current denial/async failure, the awaited error and its stack are sent exactly once to the captured application Zone's uncaught-error handler; the Navigator remains mounted with no committed route, and no silent fallback to `/` occurs. The current synchronous `_mounted` path must add an explicit async error observer in 14D; that is within existing Navigator ownership, not a new composition boundary. The final hierarchy must still include a valid page presenter before modal/sheet presentation. The accepted Phase 14B native paths remain unchanged.

An alternative `RouterDriver` owns its own matching/policy implementation. The same public `RouterIntent`, `RouterSnapshot`, `FutureOr<RouterConfiguration>`, optional redirect provenance and public Navigator reevaluation/continuation APIs suffice; it must not import built-in matcher internals. Navigator enforces staleness and validates final configuration identically for built-in and alternative drivers. The future Phase 14E ingress path can canonicalize a platform URI into the same `RouterIntent` and use this pipeline. Delivery identity, cold/warm ingress, restoration and source-specific policy are **14E follow-ups**, not 14D work. Cold-start loading/error UX also requires separate app-level design if desired.

## Public API fidelity and minimum abstractions

Pinned compatibility target: Flutter 3.47.2 / Dart 3.13.2 (repository `COMPATIBILITY_BASELINE.md`). Flutter core `Router`, `Navigator` and `Route` do not expose this policy API. go_router uses `redirect`/`GoRouterState`; React Navigation and Expo use protected-screen declarations. The proposed `guard`, `RouteGuard`, `RoutePolicyContext`, `RoutePolicyDecision`, `RouterPolicyException`, `RouterContinuation`, `redirectContinuation`, `resumeContinuation` and `reevaluateRoutes` are intentionally **Natively-specific**, experimental names/semantics requiring approval and a full API-fidelity review before exposure. `NativeRouteState` remains a builder match value, not an async policy context. `State<T>`, `Route<T>`, `NativePageRoute<T>`, `Router`, `Navigator` and `NavigatorState` are not renamed. `Redirect`, `Allow`, `Deny`, `NavigationDecision`, `RouterPolicy`, `refresh` and bare `Continuation` were considered; the proposed names avoid an unqualified common noun or a false promise of implicit reactive refresh. No public `BuildContext` parameter is proposed for guard.

Existing abstractions inspected: the public route declaration, immutable match state, driver/configuration/intent/snapshot and Navigator transaction/lifetime model listed above. Observable new requirement: represent a pre-presentation allow/redirect/deny decision, immutable guard inputs, redirect provenance for third-party drivers, and an expiring resume intent without giving Router a route lifetime. Existing abstractions cannot distinguish policy denial from invalid configuration, or a real redirect from URI normalization; nor can `NativeRouteState` safely provide the original intent and committed snapshot. Minimum proposed additions: decision/context/exception values, one route guard callback, one optional provenance field on final configuration, and one Navigator-owned continuation value/API. There is **no** new logical stack, native callback, ABI, policy queue, native guard or platform-specific policy type.

Ownership analysis: Dart Router/driver owns interpretation and policy; Dart Navigator owns request validity, lifetime/result, queue, revision and continuation validity; native platforms own presentation/Back. Platform requirement: while Dart policy awaits, genuine native Back must remain active, and no protected native view may be published. Existing ownership is sufficient; this proposal only connects asynchronous final resolution to the established Navigator transaction entry.

Matching already retains the chosen ancestry, so one policy pass costs O(depth) after existing matching (which may inspect competing route definitions); it need not scan the whole route tree again to find parents. Each redirect rematches, for at most 16 hops. Visited-set lookup is expected O(1) per candidate; reevaluation costs one ordinary match/guard pass if no redirect. No cache or global route scan is proposed.

## Proposed acceptance matrix (before implementation)

| Area | Required proof |
| --- | --- |
| Basic | Unguarded, allow, redirect, deny; parent-only, child-only, both; parent-before-child and short circuit; sibling isolation; page/modal/sheet policy independence with valid presenter. |
| Redirect | One/multi-hop, self/two-route/longer cycles, equivalent query-name permutations share a cycle key, repeated values retain per-name order, changing-query depth limit, malformed/unmatched target, rematched ancestor policies, no intermediate partially committed hierarchy. Direct and redirected identical `/login` are a no-op without provenance-driven native work. |
| Async | Allow, redirect, callback failure, A-after-B, native Back while awaiting, **policy completes during active native gesture then cancel/commit**, top change, async redirect chain interrupted, startup success/failure, hot restart, retirement, independent nested scopes, parent removal. |
| Continuation | Original push/replace/go stack intent and six modeled source/redirect hierarchy shapes; internal retained-anchor and redirect-suffix lifetime provenance; token after settlement or valid no-op admission, single use, guards re-run, resumed redirect, invalidated by newer navigation/Back/dismissal/restart/retirement, invalid target, abandonment without pending result. |
| Results | Guarded/redirected/denied/superseded/error `push` and `replace`, incompatible typed login rejection, compatible login Future completes on removal (not Account result), allowed/redirected/denied `go`, native cancellation, removed-route settlement exactly once, stale async request completion exactly once. |
| Reevaluation | Still allowed no-op with same State/native identity/result owner; allow→redirect; deny retains committed route; explicit redirect evicts when required; repeated identical calls; concurrent newer intent; alternative driver. |
| Ownership | No native command or protected route while policy awaits; native Back remains native; one logical stack/transaction/revision; no new ABI or platform policy path. |
| Extension | Minimal alternative public driver asynchronously resolves, redirects with provenance, denies, and participates in Navigator staleness, reevaluation and continuation using only public API. |
| Runtime | Dart unit/race/property tests plus real iOS and Android navigation/presentation/back smoke and permanent Phase 14 gate; exact acceptance proof to be written before implementation. |

The approval point is the public policy/provenance/continuation contract in proposed ADR-0031. Until explicit project-owner approval, accepted ADR-0030 is unchanged and Phase 14D remains NOT STARTED.

READY FOR PROJECT-OWNER ARCHITECTURE APPROVAL

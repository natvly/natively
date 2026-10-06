# Phase 14C Router/location pre-implementation audit

**Date:** 2026-10-05. **Branch:** `phase/14-navigation` at `441b1c7` before
this documentation change. **Gate:** Phase 14C complete with project-owner
approval dated 2026-10-06. Phase 14B is complete by
project-owner sign-off in the [acceptance record](phase_14b_scoped_retirement_acceptance.md)
and [roadmap](../ROADMAP.md). Phase 14 overall remains in progress; 14D and 14E
are not started.

The required repository reading, relevant accepted ADRs, public Navigator and
bootstrap source, API audit and working-tree inspection were completed. The
approved application name is recorded in [ADR-0029](../adr/0029-native-app-api-naming.md).
The substantive contract is [accepted ADR-0030](../adr/0030-router-location-and-driver-contract.md),
approved by the project owner on 2026-10-05. Implementation must remain within
its Phase 14C scope.

## Scope and owners

14C is Dart location parsing, matching and generation; reusable route definitions;
one public Router driver interface; the Navigator path/name bridge; both
`NativeApp(home: ...)` and `NativeApp.router` composition; the Router's
`defaultLocation` as the initial application location; and committed location
synchronization. Guards, redirects and async policy remain 14D. Cold/warm
platform URI ingress, ingress identity and full third-party integration remain 14E.

Existing abstractions inspected:

- Public `Navigator`, `NavigatorState`, nearest/root `Navigator.of`, `Route<T>`,
  `RouteSettings` and `NativePageRoute<T>` in `natively_widgets`.
- Internal `NavigationRouteSpec`, `NavigationTransactions.reconcile`, committed
  revision, route-lifetime/presentation IDs and `routerGeneration`.
- `runApp(Widget)` in `natively`, one root/session, native presentation adapters
  and the canonical mutation pipeline.

Reason a new abstraction is necessary:

- At preflight, no `NativeApp`, `Router`, public driver or public declarative
  page was implemented. A reusable definition cannot be the existing one-use
  `Route<T>`. ADR-0030 accepts the immutable configuration and driver boundary
  needed to reuse Navigator's lifetime and transaction machinery.

Ownership analysis:

- Dart Navigator owns committed/staged route state, revision, keys/lifetimes,
  results and reconciliation.
- Router driver owns location-to-configuration policy, never native settlement.
- UIKit/Android own presentation and accepted interactive transitions.

Platform requirement being satisfied: none for path matching. Existing native
ownership is sufficient. The real-host `go` regression exposed a narrower native
transaction-admission gap: both hosts projected the complete desired hierarchy
from the existing command but admitted only one-entry push or prefix pop. The
accepted ADR-0023/ADR-0030 reconciliation contract requires same-depth and
multi-page page-suffix changes. Those shapes are implemented in the existing
native transaction adapters; URI matching stays in Dart and the ABI is unchanged.

## Contract and API findings

ADR-0030 uses Dart `Uri` as the sole canonical driver/configuration location
value, with developer-facing strings parsed at the boundary; strict path/query
validation, repeated query preservation, reusable `NativeRoute`/`NativeRouteState`,
one Navigator hierarchy for nested relative paths, stable definition-plus-decoded-
path-parameter keys, `go` hierarchy reconciliation, `push` suffix append with a
fresh post-commit occurrence, and `replace` as logical tail replacement. It
specifies name uniqueness, inherited parameter collision, malformed/unmatched
errors, committed-only location, direct Navigator use without a driver, and
an explicit unlocated state for imperative routes outside the path tree. The
project-owner naming amendment on 2026-10-05 uses `NativeRoute<T>` and
`NativeRouteState` for the reusable declaration and immutable builder context;
the existing `Route<T>` and `NativePageRoute<T>` retain their names. No public
namespace conflict was found. The context remains limited to 14C fields.

Accepted ADR-0030 fixes the public callable shapes.
Application-facing `Router(defaultLocation: '/')` and calls such as
`Navigator.of(context).pushPath('/store/42')` use `String`; validation and
parsing produce the single canonical driver/configuration `Uri`. An app that
starts at `/store/42` configures `Router(defaultLocation: '/store/42', ...)`.
`NativeApp.router` has no second initial-location parameter. Named calls
take `pathParameters: Map<String, String>` and
`queryParameters: Map<String, List<String>>`, preserving repeated query values.
`pushPath`/`pushNamed` and `replacePath`/`replaceNamed` return the new leaf's
typed nullable result Future; `goPath`/`goNamed` return a settlement Future.
Input errors throw before queueing; later invalidation or native rollback errors
the returned Future without changing committed state. The accepted
declarations, no-op rule, direct-route unlocated state, stack examples and
replacement result semantics are in ADR-0030. The normal
`NativeApp(home: ...)` constructor composes one direct initial page while
leaving the lower-level `Navigator` public. `RouterDriver.resolve` returns
`FutureOr<RouterConfiguration>` so 14D can admit asynchronous policy without
changing the interface; the built-in 14C Router is synchronous, and Future
results remain unsupported in 14C. No type is exported by this audit.

Pinned Flutter 3.47.2 comparison is recorded in
[phase_14_api_audit.md](phase_14_api_audit.md). Flutter `Router` is a widget with
provider/parser/delegate/back-dispatcher; Natively `Router` is path
policy implementing a Natively driver. Flutter `Page<T>` and `Route<T>` are not
interchangeable with a reusable declaration or `NavigationPage<T>`.
Both `NativeApp` constructors follow app-composition naming precedent without
claiming `WidgetsApp` or `MaterialApp` constructor compatibility. Phase 15 may
add theme, dark-theme and theme-mode configuration to this same root, but none
is admitted in Phase 14C.
`Navigator.of` remains nearest-scope lookup. `pushNamed` would be an intentional
Natively path-name deviation from Flutter's arguments signature. Dart `Uri`
supports path segments and repeated query values; no URL wrapper is needed.
Mature-framework precedent informs the Router/Navigator ownership boundary,
not a requirement to copy Flutter's delegate pipeline.

`NativelyApp` was a planned document spelling, never an exported symbol.
`NativeApp` has no current export conflict. There is no caller/template source
to migrate and no compatibility alias to deprecate. `runApp`, `Navigator`,
`NavigatorState`, `Navigator.of(context)` and `Router` names are unchanged.

## Phase 14C acceptance matrix

The matrix lists the required checks. The completed observations recorded below
are the passing evidence for the Phase 14C subset. Pure Dart expectations were
independently specified; framework tests assert committed state after settlement
rather than preparation.

Implementation progress on 2026-10-05: pure Dart route matching, named-location
generation and validation checks pass. A mounted Navigator check passes for a
query-only location update retaining page State, committed-only location during
push, nested push and a typed pop result. The public `NativeApp.router` example
launches and renders its Home route on the existing iPhone 17 Pro simulator.
At that point, the remaining acceptance rows and cancellation/restart matrix
were open. The 2026-10-06 closure evidence below supersedes that status.

On 2026-10-06, the project owner amended ADR-0030 to admit
`NativeRoute.presentation` using the existing public
`NavigationPresentation.page/modal/sheet` enum. Page is the default. An overlay
is terminal and requires an explicitly resolved base page. The Router passes
presentation through `NavigationPage` and `NavigationRouteSpec` to the existing
transaction; there is no Router-specific native presenter or route identity.
The public nested-declaration parameter is `routes`, as corrected by the
project owner on 2026-10-06; it has the same matching semantics as the earlier
`children` spelling.
The focused Router tests cover omitted and explicit page presentation, modal
and sheet projection with the retained presenter's presentation ID, invalid
overlay hierarchies, and typed results after settlement. The public Router
example also passed a mounted iPhone 17 Pro simulator test: UIKit used genuine
full-screen modal and page-sheet controllers, retained the Home presenter, and
returned the typed result. On the Android 16 emulator, the same public example
passed a mounted host test for its full-screen Fragment and Material sheet;
programmatic dismissal returned the typed result, and native Back dismissed the
sheet through the existing transaction and restored Home. These checks do not
complete the remaining Phase 14C acceptance matrix.

On 2026-10-06, `goPath` and `replacePath` exposed the same native page-suffix
admission gap on iOS 26.0 (iPhone 17 Pro simulator) and Android 16 (API 36
emulator). The existing transaction command already projects the full desired
configuration from the committed stack. Both native adapters admitted only an
exact-prefix push or prefix pop, rejecting same-depth and multi-page `go` with
`INVALID_NAVIGATION (-20)`. The adapters now reconcile the common prefix and
stage the incoming native pages through the existing transaction. Targeted
native and Dart regressions pass; the real `navigation_router_main.dart`
tap-through exercised four `go` shapes and `replacePath` on both hosts without
`-20`. This does not complete the other Phase 14C acceptance rows.

The affected Android production smoke checks passed for first-route push/pop,
forward page drawability, predictive page Back cancellation/commit, sheet
presenter and predictive Back, native sheet drag dismissal, full-screen modal
presentation, and full-screen modal retirement during both push and pop. The
modal retirement fixture had incorrectly selected `.sheet`; its entry point was
corrected to `.modal` before the two passing modal overlap checks. The nested
owner check was subsequently repaired at the existing native-root attachment
boundary: the recreated child waits until its containing presentation root is
attached before its initial prepare. Descendant-first release and recreated
parent/child push-pop checks passed on the Android 16 emulator and iOS 26.0
iPhone 17 Pro simulator. The permanent core navigation gate passed on those
configured hosts; Phase 14C's remaining Router acceptance is still open.

On 2026-10-06, the public Router example exposed a retained-page input
regression on the Android 16 (API 36) emulator: direct `go` to Store 42 and
Product 100 followed by a programmatic Product pop showed Store but left its
buttons inert. A mounted, real-touch regression failed before the repair.
FragmentManager had popped Product's back-stack entry but its separately
staged Fragment remained added and hidden. The host therefore still counted
two presentations and left Store's route viewport covered. The first failed
input boundary was that viewport's `dispatchTouchEvent`: it consumed the new
touch before Store's enabled Button and retained click listener could receive
it. Store's native node IDs and registrations were intact; Dart never received
the tap. The existing `onBackStackChanged` staged-fragment cleanup applied to
native Back only. It now also removes a hidden exiting staged Fragment for a
programmatic pop, resumes the revealed route, and lets the ordinary native
settlement clear the covered-input state. No Router-specific path or event
re-registration was added.

The mounted Android real-touch control passed after the repair for all five
constructions: direct `go` hierarchy with programmatic pop, sequential
push/push/pop, go-Store then push-Product/pop, direct hierarchy with system
Back, and direct hierarchy with programmatic pop. It retained Store's exact
Button and registry ID, delivered its real touch through the Dart callback,
and navigated again; the direct `go` case also exercised Store's push,
replace, and go-home buttons. The equivalent mounted iOS Router runtime test
passed on the iOS 26.0 iPhone 17 Pro simulator: Product popped to the same
Store controller and its retained native actions navigated again. The
permanent Android core gate was rerun through the managed runtime on the API
36 emulator: first-route/page push-pop, page drawability, page predictive
cancel/commit, sheet presenter/drag/predictive, full-screen modal presentation,
modal retirement push/pop, and nested Navigator retirement all passed. The
first combined modal-retirement attempt stalled before the fixture was ready
after a detached app session; both cases passed individually from a fresh app
process. Accepted iOS gesture and unaffected presenter checks are reused under
the gate's documented rule.

The presentation/no-op closure check on 2026-10-06 confirmed that the existing
transaction core assigns a new presentation ID when a compatible route changes
presentation, while retaining its logical lifetime and result. Its no-op check
therefore schedules the native replacement instead of discarding it. A focused
regression now asserts preparation, unchanged committed state before settlement,
the new presentation ID, retained lifetime, and later result settlement. ADR-0030
now includes presentation kind in reconciliation equality without adding it to
the base route key. Focused operation checks confirm that push may append a
top-level sheet above a retained page, while go to a standalone sheet and
replacing the sole page with an overlay reject before changing committed state.
Replacing a page tail with a modal retains its real page presenter. The public
Router mounted check also covers top-level sheet push/pop and rejects standalone
go and sole-page replacement. `NavigationPresentation` remains the single type
exported through both `natively` and `natively_widgets` public libraries.

The remaining Dart closure checks on 2026-10-06 passed. A minimal alternative
driver using only the public `RouterDriver`, `RouterConfiguration`,
`NavigationPage` and `Navigator` contract mounted, resolved named locations,
received committed snapshots, and queued a reentrant `goNamed` from
`didCommit` until the preceding native release. The existing transaction-core
regression rejects a queued replacement when its captured top lifetime is no
longer committed; the separate public Router intent policy supersedes older
queued Router intents. The built-in Router mounted test passed named go, push
and replace, native page Back cancellation and commit, stale cancelled-event
rejection, and public modal/sheet cancellation followed by native dismissal.
Each cancelled overlay retained its location and unresolved result; completion
settled that result once to `null`. These are framework-level native-event
tests, not a claim that an iOS modal swipe or Material sheet gesture was driven
in that test.

`NativeApp(home: ...)` and `NativeApp.router(...)` each prepared one initial
page under one application root in bootstrap tests. Router reassembly retained
the same root without a second prepare; restart made a new root/session epoch
and prepared the driver's default again. The combined widgets/application Dart
suite passed **569 tests, zero failures, zero skips** using the JSON reporter.
Analysis of both packages and
`git diff --check` passed. The already recorded Android API 36 permanent
core-gate rerun followed the final production Android touch repair; the edits
after it were tests, documentation, public export ordering and the public
example's root composition. The example now starts through
`NativeApp(home: ...)` rather than directly mounting its `Navigator`; it still
pushes FormScreen through `Navigator.of(context)`. The affected first-route
gate checks were rerun on the existing hosts after that change: Android API 36
`pageForwardKeepsPresenterDrawable` passed (one executed, zero failed/skipped),
including forward drawability, IME Back priority and restoration of the same
Home view; iOS 26.0 iPhone 17 Pro `testPublicNavigationApplicationRuntime`
passed (one executed, zero failed/skipped), including UIKit push/pop and Home
retention. The existing `ControlTests.testNativelyPublicFormVerticalDragAndInteractiveBack`
also passed against that rebuilt iOS app (one executed, zero failed/skipped):
vertical FormScreen drag kept the route, short edge swipe cancelled, and full
edge swipe returned Home. iOS production source was unchanged after its
accepted overlay and nested gate evidence, so the gate's explicit iOS reuse
rule applies to those unaffected paths. No new production navigation path was
introduced.

The acceptance rows below are backed by the pure Dart, mounted framework,
real-host and permanent-gate evidence above. The iOS/Android Router overlay
smoke proves genuine native presenters and dismissal; the mounted Router tests
prove location/result preservation on cancellation and exactly-once settlement
through the public API. Those framework tests inject native terminal events;
they do not independently exercise every physical modal/sheet gesture. The
existing native gesture checks in the permanent gate remain the evidence for
platform-owned interaction. Full third-party Router integration, asynchronous
policy and platform URI ingress belong to later phases. The project owner
accepted the technical evidence and approved Phase 14C as **COMPLETE** on
2026-10-06. Phase 14 overall remains **IN PROGRESS**; Phase 14D and 14E are
**NOT STARTED**.

| Area | Level | Required observation |
| --- | --- | --- |
| Root/static/unknown | Pure Dart | Explicit `/` only; static match; unmatched leaves configuration unchanged. |
| Nested/inherited paths | Pure Dart | `/store/42/product/100` yields Store then Product in one Navigator; no implicit root; inherited decoded parameters reach both builders. |
| Definition validation | Pure Dart | Duplicate ancestor parameter, ambiguous sibling, invalid child path and duplicate global name fail at construction. |
| Query/encoding | Pure Dart and framework | Repeated, missing/empty and encoded values survive; query-only go delivers a new immutable `NativeRouteState` to retained page content while preserving route/State/native identity; complete equality alone is a no-op. |
| Named generation | Pure Dart | Full ancestor path, correctly encoded segments, and failures for missing/extra path arguments. |
| Malformed URI | Pure Dart | Bad percent escape or unsupported URI component fails without fallback. |
| Push path/name | Framework | Home to nested Product appends Store and Product; Store to Product reuses Store; sibling Product push keeps the prior Product; identical pending push coalesces one result; a post-settlement repeat gets a distinct occurrence key/lifetime/result. |
| Go path/name | Framework | Shared prefix retains State/lifetime; changed store ID replaces identity; removed results settle null once; same configuration is a no-op. |
| Replace path/name | Framework | Only the current last entry ends and settles null after commit; top-level Login retains Home; nested Product replacement requires an existing compatible Store immediately below the tail; changed ancestor rejects. The returned Future is the incoming leaf result. Same-lifetime presentation replacement does not settle a result. |
| Direct/scoped Navigator | Framework | Direct operations work without Router; path/name without driver throws synchronously; nearest/root selection works with multiple scopes; an unaddressed direct top gives null committed location and native Back restores the underlying routed location after settlement. |
| Driver resolution shape | Pure Dart and framework | Built-in Router returns configuration synchronously through the `FutureOr` interface; a Future result is unsupported in 14C and cannot queue or mutate navigation. Phase 14D separately owns async policy races. |
| Public driver | Framework | Built-in and minimal alternative driver use only exports and the same Navigator queue; no native transaction internals. Full third-party integration remains 14E. |
| Initial app location | API shape, pure Dart and framework | The `NativeApp.router` signature has no `initialLocation` parameter. `Router.defaultLocation` validates/parses its constructor string once to a canonical URI; `NativeApp.router` resolves that driver default as its first hierarchy, with no second startup input or platform ingress. Invalid defaults fail without mounting an alternate page. |
| Native Back/cancel | Framework and mounted smoke | Commit updates location once; cancel preserves stack/location/result; stale events cannot overwrite later intent. |
| Reload/restart | Framework and mounted smoke | Compatible reload retains route/driver identity; restart gets a fresh session, resolves the driver's same canonical default URI and rejects old callbacks. |
| Application path | Mounted iOS/Android smoke | Both `NativeApp(home: ...)` and `NativeApp.router` mount through the existing single root; the latter resolves its first page and pushes/pops through the real host. The permanent Phase 14B navigation smoke remains green. |
| Route presentation | Pure Dart, framework and mounted iOS/Android smoke | Omitted and explicit `.page` resolve as page. `.modal` and `.sheet` preserve an explicit page presenter and reach genuine native presentations through the existing transaction. Programmatic and native dismissal settle once; cancellation preserves route/result/presentation identity. Standalone or nonterminal overlay fails before route registration. Styling remains Phase 15. |

Native smoke covers the accepted page-suffix reconciliation shapes as well as
ordinary push/pop. A new ABI, native logical router or changed interaction owner
still requires architecture review.

## Phase 14C implementation order

1. Implement the accepted public signatures; add pure Dart
   matcher/generator and validation tests.
2. Add immutable `NativeRoute` declarations, `NativeRouteState` values, pages and driver types in `natively_widgets`,
   reusing Navigator's keys, lifetime ownership and queue.
3. Add built-in Router and Navigator path/name bridge; verify push/go/logical
   replace against committed revisions.
4. Add both `NativeApp` constructors in `natively` using `runApp` and the
   existing single Navigator root; the router constructor uses only its driver's
   canonical default location, without platform ingress.
5. Verify reload/restart/native Back, run focused iOS/Android mounted smoke and
   the permanent core gate, repeat API audit and update `SUPPORTED_SURFACE.md`
   only for evidence-backed admissions.

Stop if implementation needs a second stack or lifetime identity, native path
matching, a global Router, Navigator depending on the built-in Router, a new ABI
solely for location, new native transition ownership, or early 14D/14E work.

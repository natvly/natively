# Phase 14 initial Flutter API audit

Date: 2026-09-26. At the initial inventory, no public navigation API was admitted.
The completion audit below records the subsequently verified experimental subset.
This initial inventory is retained; repeat it against implementation and conformance evidence
before admitting any public surface or closing Phase 14.

Flutter API verified: declarations in `widgets/navigator.dart` and
`widgets/router.dart` at Flutter **3.47.2**, Git commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The tag is available in the local
Flutter repository. Source digests are in
[flutter-source-provenance.txt](phase_14_evidence/flutter-source-provenance.txt).
The initial executable on PATH was Flutter 3.44.8 / Dart 3.12.2. The completion
audit uses the separately installed pinned Flutter 3.47.2 oracle. Repository baseline:
Flutter 3.47.2 / Dart 3.13.2.

## Reading these classifications

**Not admitted (pending proof)** means there is no implemented, verified native
mapping yet. Required Phase 14 behavior with that label remains required work;
the label is not permission to omit it. **Deferred** identifies a concrete later
subsystem with a known implementation path. Nothing is marked admitted now on the
basis of the proposed implementation alone. Names below are upstream symbols,
not declarations added to Natively.

## Navigator constructor and properties

The default constructor's complete parameter inventory and corresponding fields:

| Parameter/property | Initial classification and mapping decision |
| --- | --- |
| key | Not admitted pending navigation widget proof; existing keyed Element identity is the intended owner |
| pages | Not admitted pending proof of native page lifetime/reconciliation and settlement |
| onPopPage | Not admitted; synchronous application-owned pop confirmation conflicts with native settlement as the commit boundary |
| onDidRemovePage | Not admitted pending proof; notify after committed removal, never on interactive start |
| initialRoute | Not admitted pending proof; initial location belongs to the public router driver, not a second Navigator name matcher |
| onGenerateInitialRoutes | Not admitted; implicit Flutter initial-prefix generation differs from the accepted explicit matched-ancestor hierarchy |
| onGenerateRoute | Not admitted; no approved mapping of this alternate route-factory policy to the driver contract |
| onUnknownRoute | Not admitted pending routing error-policy proof; no silent fallback page |
| transitionDelegate | Not admitted; native presentation owns transitions, not Flutter overlay transition records |
| reportsRouteUpdateToEngine | Not admitted; Flutter engine route reporting is not Natively's native ingress/committed-location protocol |
| clipBehavior | Not admitted pending cross-platform presentation-container clipping proof; it must not clip platform-owned transitions/overlays |
| observers | Not admitted pending deterministic lifecycle proof; do not assert upstream timing equivalence |
| requestFocus | Not admitted pending Phase 13 handoff proof; upstream default is true, which cannot justify early incoming focus |
| restorationScopeId | Deferred to route restoration; serialize the logical configuration and rebuild native projections in a fresh session |
| routeTraversalEdgeBehavior | Deferred to route focus-traversal policy; extend existing FocusClient traversal with route boundaries |
| routeDirectionalTraversalEdgeBehavior | Deferred to directional route focus traversal; native directional focus eligibility plus explicit route boundary policy |
| defaultRouteName (static property) | Not admitted as implicit root insertion; '/' may be an explicitly configured path |

`of` and `maybeOf` take a BuildContext and `rootNavigator = false`; their intended
mapping is inherited nearest/root scope. Missing-scope behavior needs independent
tests before admission. `createState` uses existing framework State ownership.

## Navigator and NavigatorState operations

Static Navigator helpers and their NavigatorState counterparts must be audited as
separate signatures where the static form also takes BuildContext. The pinned
source exposes the following operation inventory:

| Operations | Initial classification |
| --- | --- |
| push, pop, canPop, replace, removeRoute | Not admitted pending typed results, target-lifetime and native settlement tests; mandatory Phase 14 |
| pushNamed | Not admitted pending proof; Flutter accepts routeName and arguments, whereas Natively path/name parameter policy must be an explicit deviation |
| pushReplacement, pushReplacementNamed | Not admitted pending proof; upstream result arguments for the outgoing route differ from ADR-0023's null replacement-result contract |
| maybePop | Not admitted pending native eligibility/policy proof; an async request cannot veto a native interaction after commit |
| popAndPushNamed, pushNamedAndRemoveUntil, pushAndRemoveUntil | Deferred to compound Navigator operations after foundational transaction acceptance; implement through one validated staged configuration |
| replaceRouteBelow, removeRouteBelow | Deferred to addressed stack-edit convenience operations; use explicit lifetime targeting in the same transaction model |
| popUntil, popUntilWithResult | Deferred to predicate-based stack operations; evaluate against committed entries and submit one staged delta |
| defaultGenerateInitialRoutes | Not admitted; Flutter implicit prefix expansion is not the accepted Router matching contract |
| restorablePush, restorablePushNamed, restorablePushReplacement, restorablePushReplacementNamed | Deferred to logical route restoration, not native controller serialization |
| restorablePopAndPushNamed, restorablePushNamedAndRemoveUntil, restorablePushAndRemoveUntil | Deferred to compound operations plus route restoration |
| restorableReplace, restorableReplaceRouteBelow | Deferred to addressed stack operations plus route restoration |

NavigatorState-specific public properties/hooks:

| Property/hook | Initial classification |
| --- | --- |
| focusNode | Not admitted pending route input-ownership proof; no second focus system |
| overlay | Not admitted; Flutter OverlayState has no native presentation mapping |
| restorationId, restoreState, didToggleBucket | Deferred to logical route restoration; Flutter RestorationBucket compatibility is not implied |
| userGestureInProgress, userGestureInProgressNotifier | Not admitted pending identity-bearing native interaction observation tests |
| didStartUserGesture, didStopUserGesture | Not admitted as app-invoked authority; native transactions originate interaction state |
| finalizeRoute | Not admitted as app-invoked cleanup; native release acknowledgement gates disposal |
| initState, didChangeDependencies, didUpdateWidget, deactivate, activate, dispose, build | Existing State lifecycle is reused; navigation-specific behavior remains not admitted pending tests |

ADR-0023 path/go/name extensions are Natively-specific. They must not be presented
as Flutter Navigator signatures. The lower-level public operation acknowledgement
and error channel must distinguish operation failure from a retained route's result.

## RouteSettings, Page and Route

`RouteSettings` has one const constructor with `name` and `arguments`, matching
public properties, and diagnostic `toString`. Metadata can remain platform-neutral;
it is not admitted as a navigation API until its owner and tests exist.

`Page<T>` extends RouteSettings. Complete constructor/property inventory:

| Parameter/property/method | Initial classification |
| --- | --- |
| key, name, arguments | Not admitted pending logical-key compatibility and metadata tests |
| restorationId | Deferred to logical route restoration |
| canPop | Not admitted pending pre-gesture native eligibility proof; upstream defaults true |
| onPopInvoked | Not admitted pending deterministic committed/denied/cancelled observation; do not equate all three outcomes |
| canUpdate | Not admitted pending key/type retention tests; presentation kind is deliberately excluded from logical compatibility |
| createRoute | Not admitted pending the Page/route-lifetime binding implementation |
| toString | Diagnostic only; no behavioral compatibility claim |

`Route<T>` has constructor parameters `settings` and `requestFocus`. Both are not
admitted pending lifetime/focus proof. The complete relevant declared public
property/hook inventory is:

| Property/hook | Initial classification |
| --- | --- |
| settings, navigator | Not admitted pending lifetime binding and latest-configuration tests |
| requestFocus | Not admitted pending native editing/settlement integration |
| restorationScopeId | Deferred to logical route restoration |
| overlayEntries | Not admitted; requires Flutter rendering/Overlay ownership |
| install, didPush, didAdd, didReplace | Not admitted as Flutter-compatible hooks; native staged/committed timing differs and didPush uses Flutter TickerFuture |
| willPop | Not admitted; async veto after native interaction starts is not the approved eligibility model |
| popDisposition, willHandlePopInternally | Not admitted pending proof; native eligibility and a single authoritative stack must not be bypassed |
| onPopInvoked, onPopInvokedWithResult | Not admitted pending exact lifecycle/error contract |
| currentResult, popped | Not admitted pending typed result verification; no implicit non-null native-dismiss fallback is approved |
| didPop, didComplete | Not admitted as external result-settlement authority; Navigator settles once on a verified transaction |
| didPopNext, didChangeNext | Admitted experimentally after committed adoption: insertion/next change and pop reveal; cancellation and duplicate settlement deliver neither. |
| didChangePrevious | Not admitted pending addressed removal/replacement public coverage |
| changedInternalState, changedExternalState | Not admitted as Flutter overlay invalidation hooks |
| dispose | Admitted experimentally for native-released route retirement; owner calls once after release, overrides call super to clear navigator. General scope teardown/reset remains pending. |
| isCurrent, isFirst, hasActiveRouteBelow, isActive | Not admitted pending definitions against committed state, excluding staged incoming entries |

The roadmap now uses `NativeRoute(path: ..., builder: ...)`
rather than conflating reusable route configuration with Flutter's one-use
`Route<T>` lifetime object. ADR-0030 was accepted by the project owner on
2026-10-05 and its same-day naming amendment selected `NativeRoute<T>` and
`NativeRouteState` in place of the earlier declaration/match names. The latter
is immutable routing context, distinct from framework `State<T>`, and admits
only the three Phase 14C fields. The names do not claim Flutter API equivalence.

## Router naming and third-party boundary

The pinned Flutter `Router<T>` is a StatefulWidget. Its default constructor takes
`key`, `routeInformationProvider`, `routeInformationParser`, `routerDelegate`,
`backButtonDispatcher` and `restorationScopeId`. Its `withConfig` factory takes
`key`, `config` and `restorationScopeId`. Provider/parser/delegate/dispatcher and
restoration scope are public properties. All of these are **not admitted as the
built-in Natively Router contract**: the accepted Natively Router is path policy,
not a claim to implement Flutter's widget or back dispatcher. Restoration itself
is deferred to the logical restoration subsystem described above.

Flutter RouterConfig has provider, parser, delegate and back dispatcher constructor
parameters/properties. It is not admitted as a compatibility type merely to name
Natively's independent third-party driver interface. NativeApp.router is a
Natively composition API and must accept that independent public interface.

## Phase 14C public API classifications (2026-10-05)

The project owner approved the `NativeApp` / `NativeApp.router` spelling in
[ADR-0029](../adr/0029-native-app-api-naming.md) and accepted the Router/location
and driver contract in [ADR-0030](../adr/0030-router-location-and-driver-contract.md).
The 2026-10-05 naming correction selects `NativeRoute<T>` and `NativeRouteState`.
`runApp(Widget)` remains the bootstrap; no `NativelyApp` migration alias is
needed. The Phase 14C technical acceptance evidence is recorded in the
[preflight](phase_14c_router_location_preflight.md); the project owner approved
Phase 14C completion on 2026-10-06.

| Accepted 14C surface | Pinned-baseline classification / intentional deviation |
| --- | --- |
| `NativeApp({required Widget home})` / `NativeApp.router({required RouterDriver router})` | Natively-specific alternative constructors of one application-composition widget, not Flutter `WidgetsApp` or `MaterialApp` constructor compatibility. The router form starts from `RouterDriver.defaultLocation` with no second startup input. App-level `theme`, `darkTheme` and `themeMode` are deferred to Phase 15 and are not 14C parameters. |
| `Router` | Same spelling as Flutter `Router<T>`, intentionally path policy rather than a StatefulWidget with provider/parser/delegate/back dispatcher. The complete pinned Flutter inventory above remains not admitted. |
| `RouterDriver` / intent / snapshot / configuration | Natively-specific interface/value types, not Flutter `RouterConfig`, `RouterDelegate` or `RouteInformationParser`. `resolve` has an accepted `FutureOr<RouterConfiguration>` signature to avoid a 14D interface break; only synchronous resolution is admitted in 14C. Complete declarations are in ADR-0030; implementation, technical acceptance and project-owner phase completion are recorded. |
| `NativeRoute` / `NativeRouteState` | Natively-specific reusable definition and immutable builder context, distinct from existing one-use `Route<T>`, `NativePageRoute<T>`, `RouteSettings`, and framework `State<T>`. Nested definitions use the `routes` parameter/getter. The 2026-10-06 owner amendment admits the existing `NavigationPresentation` enum as `presentation`, default `.page`, with `.modal` and `.sheet` requiring a valid base-page presenter. No Flutter route-transition API equivalence is claimed. |
| `NavigationPage<T>` | Natively-specific immutable desired descriptor with key, URI, configuration, builder and existing presentation intent; no Flutter `Page<T>` constructor/property claim. Flutter Page inventory above remains pending. |
| Navigator path/name methods | `pushPath<T>(String)` and `pushNamed<T>(String, {pathParameters: Map<String, String>, queryParameters: Map<String, List<String>>})` return `Future<T?>`; `goPath`/`goNamed` return `Future<void>`; `replacePath<T>`/`replaceNamed<T>` return the incoming leaf's `Future<T?>`. Static helpers add a context first and optional `rootNavigator`. These are Natively-specific. Flutter `Navigator.pushNamed` uses a route name and `arguments`; Natively's same spelling deliberately means generated path/name resolution with inherited and repeated query parameters. No Flutter signature compatibility is claimed. Missing driver throws synchronously. The 14C test evidence and project-owner completion approval are recorded. |

`NativeRoute<T>`, `NativeRouteState`, `NavigationPage<T>`, `RouterIntent`,
`RouterSnapshot`, `RouterEntry`, and `RouterConfiguration` are accepted
Natively-specific names, not aliases for pinned Flutter `Route<T>`, `Page<T>`,
`RouteInformation`, `RouterDelegate` or `RouterConfig`. The current public
`Route<T>` remains one-use; `Navigator.push(Route<T>)`, `pop` and `canPop` keep
their existing signatures. The optional `router:` parameter on
`Navigator`, `NativeApp(home: ...)`, and
`NativeApp.router({required RouterDriver router})` are not Flutter constructor
compatibility claims. `Navigator.router` is not a constructor. The
complete pinned Flutter `Router`
and `Page` inventories above remain not admitted. Query-only retained-page
updates, typed result settlement and native cancellation are covered in the
Phase 14C acceptance record. Project-owner completion approval was granted on
2026-10-06.

The [14C preflight](phase_14c_router_location_preflight.md) records ownership,
acceptance evidence and implementation order. No pending Flutter parameter is
promoted by this audit alone; Phase 14C is complete with project-owner sign-off
dated 2026-10-06.

## Phase 14D policy API audit (2026-10-07)

The pinned baseline remains Flutter 3.47.2 / Dart 3.13.2. The complete Flutter
`Router`, `Navigator`, `Route`, and `Page` inventories above were rechecked for
this policy addition. Flutter core has no route-guard or redirect-continuation
constructor/property in that inventory. The accepted [ADR-0031](../adr/0031-router-policy-and-redirect-continuation.md)
therefore admits an **experimental Natively-specific policy contract**, not new
Flutter compatibility claims. The existing `Navigator` constructor and
imperative navigation signatures are unchanged.

| Phase 14D public surface | Classification / boundary |
| --- | --- |
| `NativeRoute.guard: RouteGuard?`, where `RouteGuard = FutureOr<String?> Function(NativeRouteState)` | Admitted experimentally as Natively policy. `null` allows; an absolute application location redirects. The immutable state carries only the already admitted location and decoded parameters, with no `BuildContext` or mounted lifetime. No `RoutePolicyContext`, typed allow/deny wrapper, or Flutter guard signature is claimed. |
| `Router.refreshListenable: Listenable?` | Admitted experimentally for the built-in Natively Router. The application owns the source; each mounted Navigator owns its subscription. This is not Flutter core `Router<T>`'s route-information provider or delegate. |
| `RouterDriver.resolve` returning its existing `FutureOr<RouterConfiguration>` | The asynchronous side of the already accepted 14C public signature is now admitted. Alternative drivers retain the same public entry point. |
| `RouterConfiguration.redirectedFrom`, `RouterPolicyException` and `RouterPolicyFailureReason` | Admitted experimentally as Natively-specific request provenance and framework-defined policy failure values. They are not Flutter `Route`, `RouteSettings`, or `RouteInformation` properties. |
| `NavigatorState.reevaluateRoutes` | Admitted experimentally as the manual trigger for the same policy evaluator used by `refreshListenable`. It retries a valid internal original redirected intent first; otherwise it reevaluates the current routed location. `RouterContinuation`, `redirectContinuation` and `resumeContinuation` are not public after the explicit 2026-10-07 project-owner correction. |
| Foundation `Listenable` and `ChangeNotifier` | Their admitted member surface and explicit exclusions remain classified in [API_FIDELITY.md](../API_FIDELITY.md). The existing `ChangeNotifier` type is now exported through the canonical `package:natively` barrel so a public Router example can supply `refreshListenable` without another notification abstraction. |

`NativeApp.router({required RouterDriver router})` remains the only router app
constructor. Its startup location still comes solely from
`RouterDriver.defaultLocation`; Phase 14D adds asynchronous policy evaluation
inside the mounted Navigator, not another startup parameter. Phase 14E URI
ingress implementation is in progress and has no completed public support claim. The technical evidence and remaining checks are tracked
in the [Phase 14D implementation acceptance record](phase_14d_policy_implementation_acceptance.md).

The 2026-10-07 deferred typed-result amendment adds no public symbol. For a
redirected `pushPath<T>` or `replacePath<T>`, the existing returned Future stays
unbound to a route while policy-created routes are current; after the intended
destination commits, it forwards that real route's result. Redirect target
types do not constrain `T`. Direct navigation and `go` keep their existing
result contracts.

The 2026-10-07 unannotated-route correction also adds no public symbol. Dart
infers `NativeRoute<Object?>` and `NavigationPage<Object?>` for an ordinary
unannotated declaration, so a typed `pushPath<T>` or `replacePath<T>` may use
that broad declaration. The caller's requested `T` is retained across an
automatic redirected-intent retry and checked against the real route's returned
value when it pops. Explicit `NativeRoute<dynamic>` is likewise broad; a
concrete declared result type still requires the matching requested type.
The routed result Future is never converted by an unchecked Future cast.
Phase 14D technical acceptance and project-owner completion approval were
recorded on 2026-10-07 in the linked acceptance record. This does not change
the experimental classification of the admitted public policy surface. Phase
14E platform URI ingress was still in progress at that checkpoint; its later
2026-10-08 completion and experimental admission are recorded below.

## Open prerequisites

Audit any additional Flutter-like class introduced, including observers
or concrete Page/Route subclasses, rather
than inheriting this file's classifications by name. No parameter may be silently
ignored. Native capability proof, independent semantic tests and the completion
audit must replace pending classifications with evidence-backed admission.

## Public imperative slice — pre-implementation audit (2026-09-26)

Rechecked the pinned local SDK declarations of Navigator, NavigatorState, Route,
RouteSettings and Navigator initial-route callback. This slice owns public scope
and route/result adaptation in natively_widgets, preserving the proven internal
mounted host and transactions. No public commit acknowledgement is required.

Exact intended surface:
- Navigator({key, String? initialRoute, required onGenerateInitialRoutes}). The
  callback has baseline signature List<Route<dynamic>> Function(NavigatorState,
  String). It explicitly returns the initial routes; omitted initialRoute passes
  '/'. There is no automatic prefix expansion, name matcher or unknown fallback.
- Navigator.of/maybeOf(context, {rootNavigator = false}); static push<T extends
  Object?>(context, Route<T>), pop<T extends Object?>(context, [T? result]),
  canPop(context); corresponding NavigatorState instance methods.
- Route<T>({RouteSettings? settings}): settings, navigator, popped, isCurrent,
  isFirst, isActive, hasActiveRouteBelow. Native release owns final retirement.
- RouteSettings({String? name, Object? arguments}): metadata properties.
- NativePageRoute<T>({required WidgetBuilder builder, RouteSettings? settings}):
  deliberately Natively-specific, native page presentation, retained content.
  It does not claim MaterialPageRoute/PageRoute/ModalRoute compatibility or
  expose Flutter animation/overlay ownership. Compatibility tokens and keys are
  assigned internally. A Route instance represents one lifetime and cannot be
  pushed twice.

Pre-implementation decisions for the complete inventories above:
- Navigator key, initialRoute (explicit factory argument only),
  onGenerateInitialRoutes (explicit factory only), defaultRouteName, createState,
  of/maybeOf and push/pop/canPop: admit only after scoped tests and runtime proof.
  This supersedes the initial classification of onGenerateInitialRoutes: the
  callback supplies an explicit hierarchy, so admitting it does not admit
  Flutter's defaultGenerateInitialRoutes prefix-generation policy.
- Navigator pages/onDidRemovePage, observers, requestFocus and gesture status:
  not admitted pending their required Phase 14 reconciliation/lifecycle/editing
  proof. All remaining constructor parameters, operations and State properties
  retain their individually recorded classifications in the tables above.
- Route settings/navigator/popped/isCurrent/isFirst/isActive/hasActiveRouteBelow:
  admit only after scope/result and committed-state tests. Constructor requestFocus
  and all other properties/hooks retain the classifications above. Route building
  belongs to the Natively-specific concrete NativePageRoute. No custom Flutter
  overlay Route subclass is accepted as if it had a native mapping.
- RouteSettings name/arguments: admit after metadata tests. toString remains
  diagnostic with no exact Flutter formatting claim.
- NativePageRoute: builder and settings are the complete constructor surface;
  inherited admitted properties use Route lifetime semantics. No additional
  baseline class is implied by its name.

Intentional deviations: required explicit initial-route factory, native transition
visuals/timing, committed-only route queries, async native pop settlement, missing
scope StateError, and omitted unsupported/deferred baseline parameters (compile-
time rejection rather than silent defaults). Result futures retain typed nullability;
pop failures report through the existing asynchronous Dart error channel. This is
an experimental partial interface, not completion of the public Navigator milestone.

Existing abstractions inspected: mounted host, transaction/result/commit objects,
InheritedWidget and Form scope, NativeControlRoot mount/event pipeline, existing
public exports. New public types are needed to express routes and scope without
exposing transaction identities, compatibility tokens or mounting callbacks.

### Public imperative slice — completion audit

The complete inventories above were rechecked after implementation. The exact
pre-implementation surface is now **admitted experimentally**, with the following
scope and evidence. No other row changes classification; pending required Phase
14 work remains required rather than being silently excluded from the milestone.

| Surface | Classification and evidence |
| --- | --- |
| Navigator key, initialRoute, onGenerateInitialRoutes, defaultRouteName, createState | Admitted now, experimental: ordinary StatefulWidget identity and explicit initial factory; bootstrap tests check default '/' and explicit '/entry'. Factory is required; no implicit hierarchy. |
| Navigator.of/maybeOf with rootNavigator; static/instance push/pop/canPop | Admitted now, experimental: independent pinned Flutter oracle plus real-engine bootstrap tests for nearest/root/missing scope, Navigator's own context, typed results, type rejection before commands and committed-only canPop. |
| NavigatorState standard State lifecycle hooks | Existing State contract only. Changing initial factory after mount does not reset the stack. Arbitrary mounted Navigator-scope retirement remains not admitted pending native release integration. |
| Route settings/navigator/popped/isCurrent/isFirst/isActive/hasActiveRouteBelow | Admitted now, experimental: bootstrap tests verify metadata, incoming exclusion, covered route state, result once at settlement and navigator retained until release. One instance is one lifetime; reuse is rejected. |
| RouteSettings name/arguments | Admitted now, experimental: immutable metadata; pinned oracle and Natively tests. No exact diagnostic toString compatibility claim. |
| NativePageRoute builder/settings | Admitted now, experimental: existing measured mounted root and native page adapters. Application developers supply only a builder and optional metadata. Android and iOS public-only runApp/push/pop instrumentation passes; native adapter evidence is retained. |

The public wrapper consumes operation acknowledgements internally. Push returns
only Future<T?>; insertion errors reach that future. Pop is void as in the baseline;
a wrong result type throws synchronously before queueing, and later operation
failure uses the ordinary uncaught asynchronous error channel. No separate public
commit future or compatibility token is exposed.

Rapid repeated input has a narrow experimental admission rule: while a push from
one committed source is pending, another push with the same route type, result
type, name, and arguments shares the admitted route's result future. A repeated
pop of the same committed top route is ignored while its departure is pending.
This coalescing is an intentional deviation from independent Flutter calls;
the public API cannot infer whether two identical calls came from one accidental
double tap or from two intentional actions. Distinct route metadata remains
independently queued and is revalidated against the committed revision.

The runnable `example/counter/lib/navigation_public_main.dart` imports only
`package:natively/natively.dart`. The previous internal runtime fixture is retained
as internal acceptance evidence, not relabelled as public API or removed.

Flutter API verified: yes, Navigator/State, Route/Settings complete relevant
inventory and two public-behavior oracle tests on Flutter 3.47.2 / Dart 3.13.2.
Intentional deviations: the pre-implementation list above; native presentation
visuals and settlement timing, required explicit initial factory, partial member
surface, no application-owned lifecycle/overlay/focus hooks. The broader public
Navigator milestone and Phase 14 are not complete.

### Route disposal hook pre-implementation audit — 26 September 2026

The complete Route inventory above remains authoritative. This slice checks
Flutter 3.47.2 widgets Route.dispose(): owner-invoked, no arguments, void return;
subclasses call super, which clears navigator association. Existing transaction
release owns retirement and already rejects duplicate release events. Extend
Route and the mounted owner's existing release callback; no new lifecycle owner.
Admit only after tests prove no cleanup at pop settlement, cleanup once at native
release, and association cleared by super. General scope teardown, reset and the
remaining lifecycle hooks retain their existing pending classifications.

Post-implementation audit: the complete inventory is unchanged except dispose.
Public bootstrap evidence verifies zero calls at settlement, one after release,
duplicate release ignored, and owner association available before super/cleared
after super. The pinned Flutter oracle verifies the shared owner-hook ordering,
single cleanup and cleared association after completed pop. Native release is
Natively's timing boundary; Flutter overlay disposal is not implemented.

### Committed adjacency hooks pre-implementation audit — 26 September 2026

Checked pinned Flutter Route.didChangeNext(Route<dynamic>?),
didChangePrevious(Route<dynamic>?) and didPopNext(Route<dynamic>): all void,
owner-invoked hooks. Next is announced on insertion and subsequent adjacency
changes; pop reveal uses didPopNext instead. Previous is not announced immediately
after push. The complete Route inventory above still applies. Natively will
notify only after verified committed adoption, never staging or cancellation;
this timing difference is intentional under ADR-0023. Existing mounted deferred
event ingress and transaction before/desired identity own delivery. No observer
service or second route state model is needed.

Post-implementation: didChangeNext and didPopNext pass public runtime tests and
pinned Flutter oracle checks for the shared insertion/coverage/reveal sequence.
Natively delivers after native settlement; Flutter transition timing is not claimed.
Cancellation, rollback and duplicate terminal events do not repeat notifications.
didChangePrevious remains unexposed until its public mutation paths are tested.

### ADR-0025 scoped retirement audit — 2 October 2026

Rechecked the complete pinned Flutter 3.47.2 `Navigator`, `NavigatorState`,
`Route`, and `RouteSettings` inventory above against the current scoped-retirement
changes. Removing a mounted Navigator subtree is framework Element lifecycle;
the accepted retirement request and native release event are internal protocol,
not public operations. The current public declarations add no `retire`,
`releaseNative`, `disposeNative`, or equivalent Navigator helper.

| Affected surface | Classification for this gate | Reason |
| --- | --- | --- |
| `Navigator`/`NavigatorState` constructor, properties and operations already listed above | ADMITTED only for the existing experimental subset | ADR-0025 adds no constructor parameter or callable public operation; the earlier deferred and not-admitted inventory remains unchanged. |
| `Route.dispose()` | ADMITTED for verified native-released route disposal; scoped-subtree completion remains OPEN | The owner still invokes the existing hook after native release. Full subtree disposal-once and interactive retirement evidence are not yet complete, so this audit does not expand the public promise. |
| Navigator subtree removal | Internal lifecycle, not a new Flutter API admission | Element unmount starts the native lease. Application code removes the widget from its parent; it does not call a new public retirement method. |
| Declarative pages, Router, replace/remove helpers, observers and gesture hooks | DEFERRED or NOT ADMITTED as classified above | Scoped retirement supplies native cleanup only; it does not establish their public semantics or introduce another stack authority. |

Flutter API verified: pinned Flutter 3.47.2 / Dart 3.13.2 inventory already
recorded above; no new upstream member is claimed. Intentional deviations:
native release gates disposal and Natively does not expose Flutter overlay
transition ownership. The ADR-0025 acceptance gate remains open independently
of this source audit.

### Phase 14E ingress and configuration-only transaction audit — 8 October 2026

Rechecked this complete pinned Flutter 3.47.2 / Dart 3.13.2 navigation
inventory against the Phase 14E ingress handoff and accepted ADR-0034
configuration-only transaction. The public `NativeApp.router`, `RouterDriver`,
`Router`, `NativeRoute<T>`, `NativeRouteState`, and Navigator path/name subset
retain the Phase 14C/14D experimental classifications above. URI mapping,
delivery-envelope identity/acknowledgement, and zero-edit preparation are
internal pathways through those admitted declarations; they introduce no
Flutter constructor parameter, property, operation, or upstream compatibility
claim. A query-only URI update uses the existing `go` route configuration
semantics and preserves its presentation identity.

The Phase 14E platform URI ingress capability remains unadmitted in
`SUPPORTED_SURFACE.md` while W04, I03, L02 and G03 are partial and the project
owner has not approved phase completion. Previously deferred and not-admitted
Flutter members in this inventory are unchanged. Physical iOS production-domain
association is the separate owner-approved ADR-0033 deferral, not an admission
or a framework-ingress exemption.

Flutter API verified: existing complete pinned Flutter 3.47.2 / Dart 3.13.2
inventory and recorded source provenance; Phase 14E adds no Flutter-like
declaration. Intentional deviations: the Natively-specific Router/path API,
native presentation and settlement timing, and partial Navigator member
surface already classified above. This is a status audit, not Phase 14E
completion.

Final Phase 14E review on 8 October rechecked the changed public exports and
the external RouterDriver consumer against that inventory. The external
consumer and Counter Router fixtures analyzed without issues; the full
repository verifier passed. The iOS runner startup-order repair and focused
scene/sheet tests add no public Dart member. All previously deferred or not
admitted baseline members retain their classifications. The experimental
navigation subset and the withheld Phase 14E platform-ingress admission stayed
unchanged until project-owner acceptance. **G03's technical API and document
audit was verified before the owner decision.** The project owner accepted
Phase 14E and Phase 14 completion on 8 October 2026. The Phase 14E framework
URI ingress is now admitted as experimental in `SUPPORTED_SURFACE.md`; N02's
physical iOS production-domain association and normal OS selection remain
deferred under ADR-0033. No Flutter-like public member was added or promoted.

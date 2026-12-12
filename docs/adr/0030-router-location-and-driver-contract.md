# ADR-0030: Router location and public driver contract

- **Status**: Accepted by explicit project-owner approval on 2026-10-05; presentation amendment approved on 2026-10-06
- **Date**: 2026-10-05
- **Phase**: 14C
- **Extends**: [ADR-0023](0023-native-navigation-and-routing.md)
- **Naming**: [ADR-0029](0029-native-app-api-naming.md) is accepted independently

**Project-owner naming amendment (2026-10-05):** The accepted reusable Router
declaration is `NativeRoute<T>` and its immutable builder context is
`NativeRouteState`. These replace the earlier proposed `RouteDefinition<T>` and
`RouteMatch` spellings. The existing one-use `Route<T>` and imperative
`NativePageRoute<T>` remain unchanged. This amendment changes names only; the
admitted 14C fields and the exclusions for 14D and 14E are unchanged.

**Project-owner presentation amendment (2026-10-06):** `NativeRoute<T>`
accepts the existing `NavigationPresentation` with `.page` as its default.
`.modal` and `.sheet` use the existing `NavigationPage` →
`NavigationRouteSpec` → Navigator transaction path and genuine native
presentations. No new enum, native router or route identity is introduced.
An overlay requires an explicit valid base-page presenter; a standalone overlay
default location or an overlay ancestor is invalid. This admission covers
presentation intent, not detents, chrome, styling, guards or URI ingress.

**Project-owner nested-declaration naming correction (2026-10-06):**
`NativeRoute<T>` calls its nested route declarations `routes`, matching the
top-level `Router.routes` vocabulary. This changes only the public parameter
and getter name; path matching and route identity are unchanged.

## Context

At decision time, Phase 14B had completed Navigator ownership and native presentation. The public
`Route<T>` is a one-use logical lifetime object; `NativePageRoute<T>` supplies a
builder for that lifetime. `NavigationRouteSpec`, `NavigationTransactions.reconcile`,
and `routerGeneration` already provide internal keyed configuration and revision
handling, but neither exposed a public Router driver or repeatable declarative page API.
`Navigator.of(context)` already resolves the nearest scope. `runApp(Widget)` remains
the application bootstrap. `NativeApp` was then only an approved planned name;
Phase 14C implementation has since added it.

ADR-0023 fixes the authority boundary and broad path semantics, but intentionally
leaves exact public driver, location, route-definition identity and repeated-
destination policy to the API audit. Those choices change public compatibility
promises and must be reviewed as an architectural decision before code is added.

Existing abstractions inspected:

- `Navigator`, `NavigatorState`, `Route<T>`, `NativePageRoute<T>`, and the nearest
  inherited Navigator scope;
- internal `NavigationRouteSpec`, `NavigationTransactions.reconcile`, committed
  revision, transaction queue, and `routerGeneration`;
- the single `runApp` bootstrap, existing native presentation adapters, and
  canonical mutation pipeline.

Reason a new abstraction is necessary:

- A route definition must be reusable across location resolutions; the existing
  `Route<T>` is deliberately one-use. A small immutable page/configuration value
  and a public driver boundary are needed to let the built-in and alternative
  routers produce the same Navigator configuration without exposing transactions.

Ownership analysis:

- **Dart Navigator owns:** the sole committed route stack, route lifetime and
  result, page-key compatibility, queued operations, revision and native settlement.
- **Router driver owns:** location interpretation and immutable desired page
  configuration; the built-in driver additionally owns path/name matching.
- **Native platform owns:** presentation and accepted interactive transitions.

Platform requirement being satisfied: none for URI matching. Paths and names stay
in Dart; an existing Navigator transaction projects the resolved configuration.
Existing ownership is insufficient only because the public configuration/driver
boundary had not yet been admitted. This decision introduces no native router,
second stack, lifecycle ID, ABI opcode, or platform dependency.

## Decision

### Public surface and admission boundary

The following are **accepted public declarations** implemented in Phase 14C.
Method bodies, immutable copies, and validation are implementation
details. `external` below marks API-only declarations, not a request for native
or FFI implementations. Existing `Navigator.push(Route<T>)`, `pop`, `canPop`,
`Navigator.of` and `Navigator.maybeOf` keep their current declarations.

```dart
import 'dart:async' show FutureOr;

// package:natively_widgets; re-exported by package:natively.
enum RouterIntentKind { push, go, replace }

abstract interface class RouterDriver {
  Uri get defaultLocation;
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  );
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
  });
  void didCommit(RouterSnapshot snapshot);
}

final class Router implements RouterDriver {
  external Router({
    required List<NativeRoute<dynamic>> routes,
    required String defaultLocation,
  });
  external List<NativeRoute<dynamic>> get routes;
  @override
  external Uri get defaultLocation;
  @override
  external RouterConfiguration resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  );
  @override
  external Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
  });
  @override
  external void didCommit(RouterSnapshot snapshot);
}

final class NativeRoute<T extends Object?> {
  external NativeRoute({
    required String path,
    required Widget Function(BuildContext context, NativeRouteState state) builder,
    String? name,
    NavigationPresentation presentation = NavigationPresentation.page,
    List<NativeRoute<dynamic>> routes = const <NativeRoute<dynamic>>[],
  });
  external String get path;
  external String? get name;
  external NavigationPresentation get presentation;
  external Widget Function(BuildContext, NativeRouteState) get builder;
  external List<NativeRoute<dynamic>> get routes;
}

final class NativeRouteState {
  external Uri get location;
  external Map<String, String> get pathParameters;
  external Map<String, List<String>> get queryParameters;
}

final class NavigationPage<T extends Object?> {
  external NavigationPage({
    required Key key,
    required Uri location,
    required Object configuration,
    required Widget Function(BuildContext context) builder,
    NavigationPresentation presentation = NavigationPresentation.page,
  });
  external Key get key;
  external Uri get location;
  external Object get configuration;
  external NavigationPresentation get presentation;
  external Widget Function(BuildContext context) get builder;
}

final class RouterIntent {
  external RouterIntentKind get kind;
  external Uri get location;
}

final class RouterEntry {
  external Key get key;
  external NavigationPage<dynamic>? get page;
  external Uri? get location;
}

final class RouterSnapshot {
  external int get revision;
  external List<RouterEntry> get entries;
  external Uri? get committedLocation;
}

final class RouterConfiguration {
  external RouterConfiguration({
    required Uri location,
    required List<NavigationPage<dynamic>> hierarchy,
  });
  external Uri get location;
  external List<NavigationPage<dynamic>> get hierarchy;
}

// API-only view of the existing classes. Unchanged members are shown to make
// the preservation of direct Route operations explicit.
class Navigator extends StatefulWidget {
  external const Navigator({
    Key? key,
    String? initialRoute,
    required List<Route<dynamic>> Function(
      NavigatorState navigator,
      String initialRoute,
    ) onGenerateInitialRoutes,
    RouterDriver? router,
  });
  static const String defaultRouteName = '/';
  external String? get initialRoute;
  external List<Route<dynamic>> Function(
    NavigatorState navigator,
    String initialRoute,
  ) get onGenerateInitialRoutes;
  external RouterDriver? get router;

  external static NavigatorState of(
    BuildContext context, {
    bool rootNavigator = false,
  });
  external static NavigatorState? maybeOf(
    BuildContext context, {
    bool rootNavigator = false,
  });
  external static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  );
  external static void pop<T extends Object?>(
    BuildContext context, [
    T? result,
  ]);
  external static bool canPop(BuildContext context);
  @override
  external NavigatorState createState();

  external static Future<T?> pushPath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  });
  external static Future<T?> pushNamed<T extends Object?>(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
    bool rootNavigator = false,
  });
  external static Future<void> goPath(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  });
  external static Future<void> goNamed(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
    bool rootNavigator = false,
  });
  external static Future<T?> replacePath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  });
  external static Future<T?> replaceNamed<T extends Object?>(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
    bool rootNavigator = false,
  });
}

class NavigatorState extends State<Navigator> {
  external Uri? get committedLocation;
  external Future<T?> push<T extends Object?>(Route<T> route);
  external void pop<T extends Object?>([T? result]);
  external bool canPop();

  external Future<T?> pushPath<T extends Object?>(String path);
  external Future<T?> pushNamed<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
  });
  external Future<void> goPath(String path);
  external Future<void> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
  });
  external Future<T?> replacePath<T extends Object?>(String path);
  external Future<T?> replaceNamed<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters =
        const <String, List<String>>{},
  });
}

// package:natively application composition:
final class NativeApp extends StatelessWidget {
  external const NativeApp({
    Key? key,
    required Widget home,
  });
  external NativeApp.router({
    Key? key,
    required RouterDriver router,
  });
  external Widget? get home;
  external RouterDriver? get router;
  @override
  external Widget build(BuildContext context);
}
```

The API-only view spells out additions to existing classes, including exact
static helper signatures. The `router:` parameter on `Navigator` is optional and
scoped to that Navigator; there is no `Navigator.router` constructor or global
driver. Both `NativeApp` constructors form one application-composition
widget in `natively`. `NativeApp(home: ...)` mounts
one Navigator with one direct native page containing `home`, so its initial
committed location is null. `NativeApp.router` supplies that Navigator's
initial-route factory internally and starts from `router.defaultLocation`.
Both use the existing single `runApp(Widget)` bootstrap/root; neither creates
another engine or navigation
authority. The lower-level `Navigator` constructor remains public for nested and
advanced composition. An alternative driver can be retained and injected without
`BuildContext`, but it returns only configuration through this interface, never
a second stack or settlement acknowledgement. Phase 15 may extend **both**
constructors with application-level `theme`, `darkTheme` and `themeMode` without
adding another wrapper; these parameters and their behavior are not part of 14C.

The built-in `Router` validates definitions and parses its string default
location when constructed, then exposes it to the driver as a canonical `Uri`.
`NativeApp.router` reads that canonical driver default for its first route
transaction; it has no separate startup-location input. `NativeRoute<T>` is
reusable; it never owns a result Future.
`NativeRouteState` is immutable and exposes inherited decoded parameters. Each
`NavigationPage<T>` is an immutable desired page: its key identifies compatible
logical configuration, `location` is the address restored if that page becomes
top, and `configuration` is an immutable value with stable equality (the built-in
driver uses the structurally compared `NativeRouteState`). Its builder changes are
delivered to retained route content through ordinary widget reconciliation.
`RouterConfiguration.hierarchy` is nonempty, root-to-leaf, contains only pages,
and its `location` equals its leaf page's location. `RouterSnapshot.entries` is
bottom-to-top; `page == null` identifies a direct `Route` entry. `location == null`
means that entry has no routed address. All lists/maps exposed here are
unmodifiable copies. Neither driver nor `RouterSnapshot` exposes native IDs,
settlement tokens or mutable Navigator state.

`Navigator.of(context)` remains the canonical nearest-scope lookup. Static path
and name helpers call `Navigator.of(context, rootNavigator: rootNavigator)`;
instance methods use only their own attached driver. If it is absent, they throw
`StateError('Navigator has no RouterDriver')` synchronously. Direct route
push/pop/canPop still work without a driver and with one.

`FutureOr<RouterConfiguration>` fixes the public driver method shape before
Phase 14D adds asynchronous guard/redirect policy. The built-in Phase 14C
`Router.resolve` returns `RouterConfiguration` synchronously, which is a valid
implementation of that interface. Phase 14C admits synchronous resolution only:
a driver that returns a `Future` is reported as unsupported without queueing or
changing committed state. Phase 14D must separately specify waiting, redirect
continuation, cancellation and stale-result ordering before asynchronous driver
results are admitted. This reserves the method signature without silently
implementing 14D policy in 14C or requiring an interface-breaking change later.

| Operation | Return and completion | Validation and failure |
| --- | --- | --- |
| `pushPath<T>` / `pushNamed<T>` | `Future<T?>` for the new leaf's result. It completes with an explicit pop value or null on native dismissal, logical removal or replacement, **after** committed native settlement; it does not complete merely because the push appeared. | Missing driver, malformed path/name/arguments, unmatched destination, unsupported result type or illegal static topology throw synchronously before queueing with an admitted synchronous driver. A later stale target, native rollback, cancellation, release failure or session fault completes the Future with an error; the committed stack/location/result remain unchanged on recoverable failure. |
| `goPath` / `goNamed` | `Future<void>` completes when the complete desired hierarchy has committed and its location has been published. A genuinely unchanged configuration completes without a native transaction. | The same synchronous input errors apply. A queued revalidation failure or native cancellation/rollback completes with an error and does not publish location or settle existing results. |
| `replacePath<T>` / `replaceNamed<T>` | `Future<T?>` is the **incoming leaf's** result, not the outgoing route's result and not a commit acknowledgement. The outgoing result completes with null only after the replacement commits; the incoming Future completes when that new leaf later exits. | The same synchronous input errors apply, plus a missing/unsupported current tail or incompatible nested parent hierarchy. A later stale-tail failure or native cancellation/rollback errors the incoming Future while keeping the outgoing result pending and committed state unchanged. |

Every queued operation resolves/revalidates against the committed revision when
it reaches the head of the Navigator queue. Synchronous checks cover input and
the current committed shape; they cannot promise that a queued target remains
valid. The project owner approved this result-admission correction on
2026-10-07. A concrete declared result type constrains the requested result type:
`T` must match it, or be `Object?` for a caller that does not need a narrower
result. An incompatible concrete contract fails before queueing. An ordinary
unannotated `NativeRoute(...)` declaration may instead be invoked by a typed
path/name request: its broad inferred declaration type (`Object?` in the
accepted Dart toolchain, also including an explicitly broad `dynamic` or
`Object?` declaration) is not itself a mismatch. For a broad declaration, the
caller request checks each non-null returned value against its requested `T`
when the real route's result settles; an incompatible value errors that
caller's Future after the real route result settles. An explicit `void`
declaration is not broad. No unchecked result Future cast is returned. The push
and replace Futures are route results, so callers observe
`committedLocation` after settlement when they need the current location; no
separate public acknowledgement token is required for ordinary navigation.

### One canonical location

Use Dart `Uri` as the sole location value inside the driver, configuration and
snapshot. Developer-facing `Router(defaultLocation: String)` and path calls use
strings, so `Navigator.of(context).pushPath('/orders/42')` is the accepted call
shape.
The boundary is **developer-facing String → validate/parse → canonical Uri →
RouterDriver**. The built-in Router parses its default at construction; each
path method parses its argument. `NativeApp.router` uses the driver's canonical
default rather than accepting another string. Only canonical `Uri` values cross
the driver boundary. There is no second location model.
Callers with an existing `Uri` use `uri.toString()` with these convenience
methods. Named calls generate a `Uri` from `pathParameters` and
`queryParameters`; the latter accepts repeated values in one list. `path`
strings may contain a query. The unmatched-location amendment below also
admits fragments for incoming locations on the built-in Router. Empty paths,
relative paths and unsupported URI components fail before queueing.

The original Phase 14C contract accepted an absolute
path beginning with `/`, optional query, and no scheme, authority, user info,
port or fragment. A path input that violates this subset fails rather than being
silently normalized. The root is exactly `/`; it is included in a hierarchy only
when a definition explicitly matches it. Parse and generate via Dart URI APIs,
with explicit validation of malformed percent escapes and decoded segments.
No `Location` wrapper or second URL model is necessary.

Path segments are compared after percent decoding, so encoded `/` remains one
segment; generated paths encode each parameter as a segment, not by string
concatenation. The location's path spelling is canonicalized from matched
definition literals plus encoded decoded parameters. Query names and values are
decoded through `Uri.queryParametersAll`; repeated values are retained in order
for each name. Missing is distinct from an explicitly empty value. A single-
value accessor must reject a repeated name rather than discard values. Query
names do not collide with path parameter names because they occupy separate
namespaces. Query parameter iteration order across different names is not an
identity guarantee; generation uses a deterministic sorted-name order while
preserving each name's value order. A query-only change updates match data and
location without replacing a compatible route lifetime.

### Accepted amendment — unmatched application locations, 29 November 2026

The built-in Router resolves a valid incoming application location without a
matching definition to one ordinary native page. The optional
`Router.errorBuilder` receives the same `BuildContext` and `NativeRouteState`
as a regular builder. Its `location` is the requested application URI as
parsed by Dart, including query and fragment. `pathParameters` is empty, and
`queryParameters` retains repeated decoded values. Without a custom builder,
the page shows “Page not found” and uses the ordinary native AppBar and Back.

The Router-wide guard sees the fallback state before it can render. Only a
fully matched chain supplies route-local guards. Redirect targets and the
configured default must still match authored routes. Invalid definitions,
invalid locations, unknown names, policy failures, and builder exceptions keep
their error paths. Navigator owns page lifetime and results. Push appends one
page, and go reconciles to one page, including a cold ingress with an empty
stack. These are the existing Navigator operations.

This amendment admits optional fragments in incoming locations for the
built-in Router. Path matching ignores the fragment. A matched hierarchy keeps
the fragment on its leaf and retains canonical query ordering. A fallback
keeps the requested URI as supplied to the Router without regenerating its
query. Default locations, names, sidebar section paths and guard redirect
targets keep their authored path rules. HTTPS ingress preserves query and
fragment after the configured origin and prefix are validated and mapped.

### Definitions, matching and generation

The built-in Router validates its definition tree at construction. Top-level
paths are absolute; child paths may begin with an optional `/`, but remain
relative to their parent. The two child spellings `buy` and `/buy` have the
same canonical path and route identity beneath a parent. A child inherits all ancestor path
parameters. Duplicate parameter names in one ancestry, duplicate route names
globally, ambiguous sibling patterns, and empty dynamic names fail at
configuration time. Static segments take precedence only where
the definition set has been validated unambiguous; declaration order cannot
silently change a match. A named definition generates its full ancestor path
from exactly the required inherited and local parameter names. Missing or extra
path arguments and invalid values fail; query arguments remain separate and may
repeat. The generated `Uri` is fed through the same matcher as direct path input.

For `/store/:storeId` with child `product/:productId`, the location
`/store/42/product/100` resolves to one Navigator hierarchy: Store(42), then
Product(42,100). It creates no nested Navigator. Unmatched locations, malformed
escapes, invalid generated arguments and configuration ambiguity fail before a
Navigator transaction; the committed configuration/location remains unchanged.
There is no implicit unknown route, root page, or fallback to `/`.

### Identity, operations and committed location

A resolved page's base logical key derives from its full route-definition path
template and decoded inherited path parameters. It is stable across equivalent
Router objects and hot reload. Query values and presentation kind are excluded.
Thus Store(42) is retained when navigating to its Product child; Store(99) is a
different logical page. `NativeRoute` does not accept a separate key. The
driver does not allocate route-lifetime IDs, presentation IDs or a second stack
identity. When a pushed page duplicates a base key already in the stack,
Navigator gives that new, one-use `Route` occurrence a unique `ValueKey(route)`
as it already does for direct pushes. The descriptor's base key remains matching
metadata; its occurrence key is the actual Navigator logical key. The old and
new routes have distinct results and lifetimes. A disposed occurrence key never
revives its old lifetime or result.

`go` reconciles to **exactly** the matched ancestor hierarchy. Navigator retains
the longest compatible common prefix by actual logical key and page/result type,
replaces the changed suffix through its existing transaction path, and settles
removed results with null after native settlement. It never implicitly adds an
unmatched Home. It is a no-op only if the entire desired hierarchy has the same
keys, compatible types, per-page locations, presentation kinds and structurally
equal configuration values as the committed hierarchy. Presentation kind is not
part of logical identity: changing only that kind retains the route lifetime and
result but replaces its native presentation through the existing transaction.
A query-only change keeps each compatible
page's route lifetime, State and native identity, but replaces its immutable
`NavigationPage` configuration and builder and marks its content for ordinary
rebuild; the new query is published only on settlement. No new route result is
created. A retained page's builder receives a new `NativeRouteState` whose `location`
is that page's matched prefix with the target query, so a later native Back
restores the ancestor's updated location. A builder-only change from hot reload
uses framework reassembly, independent of go's configuration equality.

`push` always appends a **new destination leaf**. It retains the entire current
stack. Of the destination's matched parent hierarchy, it reuses the longest
compatible ancestry already in the active routed branch ending at the current
top, even if that branch ends in a sibling product; then it appends the missing
parents and leaf. If no parent is reusable, it appends the full matched hierarchy
above the current stack. A parent is reusable only when its definition/decoded
parameter identity and inherited ancestry match; an unrelated direct route on
top breaks the active routed branch. Every appended entry is a fresh lifetime;
actual logical keys remain unique as described above. Identical pending pushes
from the same committed revision and top lifetime to the same canonical target,
leaf result type and operation kind coalesce into **one** pending push and the
same `Future<T?>`, even when one call used a name and the other a path. Both
callers see the same eventual result or insertion error. A call after that push
settles is a new request and creates a fresh route/lifetime/result, even if the
location and query are identical. This is the existing public rapid-input rule,
applied to a canonical routed destination; it is not a visited-location cache.

`replace` removes exactly the committed **last entry**, the current tail, and
installs one fresh destination leaf there. Earlier entries remain in order and
keep their lifetimes and results. A top-level destination has no required route
parents and can replace any page tail. For a nested destination, its complete
matched parent hierarchy must already be present as the compatible suffix of
the entries **below** the tail, ending at its immediate parent; none of those
parents is appended, removed or replaced. Otherwise `replace` rejects before
mutation; the caller uses `go` for a multi-page hierarchy change. The outgoing
tail result settles null after the logical replacement commits. The incoming
leaf owns the `Future<T?>` returned by `replace`; it completes later when that
new route exits. Presentation replacement for the **same** compatible key and
lifetime is separate, does not perform this logical operation and does not
settle the existing result.

The following examples use `/home`, `/store/:storeId` with child
`product/:productId`, plus top-level `/profile` and `/login`. `Store(42)` and
`Product(100)` abbreviate decoded route matches; repeated leaf occurrences have
distinct hidden Navigator keys even when their labels match.

| Before committed stack | Call | After successful native settlement |
| --- | --- | --- |
| `[Home]` | `pushPath('/store/42/product/100')` | `[Home, Store(42), Product(100)]`; both Store and Product are appended. |
| `[Store(42)]` | `pushPath('/store/42/product/100')` | `[Store(42), Product(100)]`; existing Store is retained. |
| `[Store(42), Product(100)]` | `pushPath('/store/42/product/101')` | `[Store(42), Product(100), Product(101)]`; both existing entries remain. |
| `[Home]` | `goPath('/store/42/product/100')` | `[Store(42), Product(100)]`; unrelated Home is removed, its result settles null. |
| `[Home, Profile]` | `replacePath('/login')` | `[Home, Login]`; only Profile is replaced, its result settles null. |
| `[Store(42), Product(100)]` | `replacePath('/store/42/product/101')` | `[Store(42), Product(101)]`; Store is retained and only Product(100) ends. |
| `[Home, Profile]` | `replacePath('/store/42/product/101')` | Rejected before mutation: Store(42) is not an existing parent below Profile. |
| `[Store(42), Product(100)]` | `pushPath('/store/42/product/100')` after the previous push settled | `[Store(42), Product(100), Product(100)²]`; the second Product has a fresh occurrence key, lifetime and result. |

These are complete application-composition examples. `HomePage`, `StorePage`,
`ProductPage` and `LoginPage` stand for ordinary application widgets; route
definitions are reusable configuration rather than one-use `Route` objects.

```dart
void main() {
  runApp(
    NativeApp(
      home: const HomePage(),
    ),
  );
}
```

```dart
final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute<Object?>(
      path: '/',
      name: 'home',
      builder: (context, state) => const HomePage(),
    ),
    NativeRoute<Object?>(
      path: '/store/:storeId',
      name: 'store',
      builder: (context, state) => StorePage(
        storeId: state.pathParameters['storeId']!,
      ),
      routes: [
        NativeRoute<String>(
          path: 'product/:productId',
          name: 'product',
          builder: (context, state) => ProductPage(
            storeId: state.pathParameters['storeId']!,
            productId: state.pathParameters['productId']!,
          ),
        ),
      ],
    ),
    NativeRoute<Object?>(
      path: '/login',
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
  ],
);

void main() {
  runApp(
    NativeApp.router(
      router: router,
    ),
  );
}
```

To start this application at `/store/42` in Phase 14C, configure that path as
`Router(defaultLocation: '/store/42', routes: [...])` instead. `NativeApp.router`
always uses its driver's default; platform URI ingress belongs to Phase 14E.

Inside a widget with a `BuildContext`, the canonical navigation entry point is
`Navigator.of(context)`; no global `navigator` object is implied:

```dart
final directResult = Navigator.of(context).push(
  NativePageRoute<String>(builder: (context) => const DetailsPage()),
);
final detailResult = Navigator.of(context)
    .pushPath<String>('/store/42/product/100');
final namedResult = Navigator.of(context).pushNamed<String>(
  'product',
  pathParameters: {'storeId': '42', 'productId': '100'},
  queryParameters: {'tag': ['sale', 'featured']},
);
await Navigator.of(context).goPath('/store/42/product/100?tab=specs');
await Navigator.of(context).goNamed(
  'product',
  pathParameters: {'storeId': '42', 'productId': '100'},
);
final replacementResult = Navigator.of(context)
    .replacePath<String>('/store/42/product/101');
final namedReplacement = Navigator.of(context).replaceNamed<String>(
  'product',
  pathParameters: {'storeId': '42', 'productId': '101'},
);
final hasPreviousPage = Navigator.of(context).canPop();
Navigator.of(context).pop<String>('done');
```

The `push` and `replace` variables above are route-result Futures; awaiting
them immediately waits for that route to leave. `go` is the settlement Future.

All three operations revalidate at dequeue against the then-current committed
revision and target identity. Accepted native cancellation changes neither
stack, location nor result. Successful native settlement promotes the committed
stack once; only then does the driver observe its committed configuration and
derive/update the public location, including after native Back. Staged routes
and prepared native presentations are never exposed as committed location.
Direct imperative routes not represented by the built-in path tree retain their
Navigator authority. Each committed entry carries its own optional routed
location provenance. `NavigatorState.committedLocation` and
`RouterSnapshot.committedLocation` equal the top entry's URI when its page is
routed, and are **null** when the top entry is an unaddressed direct `Route`.
The driver must not fabricate a URI for that route or report a stale previous
location as current. If such a direct route is popped, the newly exposed routed
entry's URI becomes current only after native settlement. Direct pop, native Back,
go and replace publish the same read-only snapshot after successful settlement;
native cancellation publishes nothing and leaves location unchanged. Nested
path matches create one hierarchy in one Navigator, never nested Navigators.

The 2026-10-06 amendment admits page, modal and sheet public definitions through
the existing presentation model. A resolved modal or sheet must have the valid
base-page presenter required by ADR-0023; matching never invents one. Only a
terminal route may be an overlay. Presentation alone does not change the base
logical route identity. Native dismissal and cancellation retain the existing
Navigator transaction and result-settlement rules.

Operation admission uses the resulting hierarchy, not the destination's
declaration in isolation. `push` keeps the committed stack: a top-level sheet
or modal may be appended when its current tail is a real page presenter.
`go` uses exactly the resolved hierarchy, so a standalone top-level overlay is
invalid even if Home was previously committed; a matched page followed by a
terminal overlay is valid. `replace` retains all entries below the current
tail and may install an overlay only when those retained entries include its
real page presenter. Replacing the sole page with an overlay is invalid.
`defaultLocation` must resolve to a hierarchy beginning with a page. No
operation manufactures an implicit root, Home, or hidden presenter.

### Phase boundary and evidence

Phase 14C admits synchronous matching and the built-in Router's
`defaultLocation` string, parsed to a canonical `Uri` at Router construction
and used for the first application location.
Guards, redirects, async policy and continuation belong to 14D. Cold/warm platform
URI ingress, ingress identity/delivery and full third-party integration proof
belong to 14E. The driver shape leaves room for those phases without performing
their work now. Phase 14C needs pure Dart matching and framework tests plus one
minimal mounted page smoke per native platform and the existing permanent native
navigation smoke gate; no native pathname matching or ABI change is expected.

## Consequences

The accepted public driver uses the existing Navigator queue and revision
model; native hosts remain unaware of paths. A dedicated immutable page value is
required because the existing one-use `Route<T>` cannot safely be a reusable
declarative definition. Flutter-like names require a complete pinned-baseline
API audit and explicit deviation labels before export. The ADR approval itself
did not classify `Router`, either `NativeApp` constructor or `NavigationPage` as
supported or experimental; the later implementation is classified experimental
in `docs/SUPPORTED_SURFACE.md`.

## Approval scope

ADR-0029 already settles the `NativeApp` spelling. The project owner approved
the following substantive contract as a unit on 2026-10-05:

1. The `RouterDriver`, `NativeRoute`, `NativeRouteState`, page, configuration and snapshot types,
   plus the exact `Navigator`, `NativeApp(home: ...)` and `NativeApp.router`
   declarations above. The normal constructor owns one direct home route; both
   constructors remain the single application-composition root for future
   app-level configuration.
2. `String` application-facing Router defaults and path calls over canonical
   driver `Uri` values, with no second startup input on `NativeApp.router`;
   strict path validation, named parameter maps and repeated query-value
   preservation.
3. The stack, logical-key, pending-push coalescing, post-settlement repeat,
   retained query update and typed result/settlement rules in this document.
4. The committed-only location rule, including null for an unaddressed direct
   top route, and the nearest-Navigator driver boundary.
5. `FutureOr<RouterConfiguration>` as the stable driver signature, with only
   synchronous resolution admitted in 14C and asynchronous policy deferred to
   14D.

This approval authorises 14C implementation and its stated acceptance checks
only. It does not admit guards, redirects, platform deep-link ingress or new
native ownership.

## Alternatives considered

- Make Router the stack owner or native path matcher: rejected by ADR-0023.
- Reuse one-use `Route<T>` as the definition: rejected because it would couple
  reusable matching to one logical lifetime and stale builder data.
- Reimplement Flutter's `Router` widget/RouterConfig pipeline: rejected for this
  native ownership contract; Flutter is an API precedent, not Natively's internal
  routing architecture.
- Add a custom location wrapper or external routing dependency: unnecessary for
  the 14C path/query subset.

## Reversal conditions

Reconsider this decision if a concrete 14C implementation cannot preserve
Navigator's sole stack/result authority; a required route kind cannot be
represented without a second lifetime identity; a pinned Flutter compatibility
audit disallows an accepted public name without a clear intentional deviation;
or an actual native capability requires a different location-to-presentation
boundary. Do not implement a workaround that silently widens ownership.

## Owner-requested opt-in diagnostics — 19 November 2026

The owner's bounded `Router(debugLogDiagnostics: true)` request adds an optional
boolean constructor parameter/readable property, default false. This is a
Natively-specific diagnostics extension, not Flutter Router or GoRouter source
compatibility. The existing Router compiled configuration and resolve/didCommit
owners supply debug-only stdout diagnostics. Navigator supplies its existing
inherited scope and actual direct shell-branch marker. No native lifecycle,
route identity, policy, committed-state, ABI or dependency boundary changes.
Builders/guards are not executed for discovery and requested/resolved locations
are never reported as committed. The [bounded contract and verification](../tasks/router_diagnostics_2026-11-19/README.md)
define privacy, per-configuration output, branch inheritance and build-mode limits.

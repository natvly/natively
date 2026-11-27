# Opt-in Router diagnostics

Owner-requested scope: `Router(debugLogDiagnostics: true)`, default false.
Implemented with scoped verification recorded below and in verification.md.

Owning module: `natively_widgets`, existing Router path policy and Navigator scope.
No native ownership, ABI, routing, lifecycle or dependency change is intended.

Existing abstractions inspected:
- Router's compiled `_RoutePattern` tree, named map, resolve/guard path and didCommit.
- Navigator's inherited scope, committed snapshot and NavigationBranchActivity.
- Foundation framework error reporting and layout's assert-only stdout diagnostics.
- go_router 17.5.0 configuration tree and logger, installed in the local pub cache.

Reason a new abstraction is necessary:
- None. Extend existing Router diagnostics and observe existing Navigator scope.
  Do not add a logger service, transport, shell discovery traversal or route owner.

Contract:
- Debug/assert-enabled only; profile/release are quiet even when true.
- Print compiled templates once per Router configuration, in declaration tree order,
  with presentation kinds, default template, and names when present.
- Configuration labels are isolate-local diagnostic IDs, not navigation identity.
- Mount reports distinguish root, nested Navigator and actual shell branch scopes.
  Internal route-first shell routers inherit enabled parent diagnostics only when
  mounted beneath the explicit NavigationBranchActivity marker. Ordinary nested
  routers/IndexedStack children do not inherit or become shell branches.
- Builders and guards never run for discovery. Unmounted branches inside builders
  cannot be listed in the parent's static configuration; they report when mounted.
- Match/redirect events describe resolution; only didCommit describes committed
  locations. Failures retain existing exception/error-report ownership. Diagnostic
  summaries contain no exception text, query values, results or parameter values.
- Rebuilding/reassembling with the same Router does not repeat its configuration;
  a newly constructed Router is a new configuration. No navigation replay is added.

Flutter API verified: the full Router/RouterConfig inventory in
[the Phase 14 audit](../phase_14_api_audit.md#router-naming-and-third-party-boundary)
remains not admitted; Natively Router is intentionally a policy object. All its
current constructor inputs/properties are admitted experimentally: routes,
defaultLocation, refreshListenable and this debugLogDiagnostics extension. Existing
resolve, locationForName and didCommit retain their contracts.
Flutter baseline: 3.47.2 / Dart 3.13.2, d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: this is a Natively diagnostics API inspired by go_router
17.5.0, not Flutter Router or go_router API compatibility. No other GoRouter
parameters are admitted. stdout follows Natively's existing reliable console path;
logging is per configuration rather than go_router's global logger toggle.

Reference: [official go_router logging documentation](https://pub.dev/documentation/go_router/17.5.0/topics/Configuration-topic.html#logging).

## Application usage and Chat example

Add `debugLogDiagnostics: true` to the existing Router declaration. No logging
package, observer registration or IDE setting is needed. Use a normal Natively
debug launch; the same stdout stream appears in the terminal and IDE Debug Console.

The current Chat declaration (`examples/chat/lib/main.dart`) has three sibling
routes. Its expected tree is below; `/chat/message` and `/new-chat` are not
children of `/` merely because navigation begins there. The commented-out shell
is not part of the active configuration. This task does not edit the owner's Chat.

```text
[Natively.Router] Router #1 configuration
Default location: / (template; values omitted)
Full paths for routes:
├── / [page]
├── /chat/message [page]
└── /new-chat [sheet]
[Natively.Router] Router #1 scope: root Navigator
[Natively.Router] Router #1 go matched / (requested)
[Natively.Router] Router #1 committed / (revision 1)
```

For nested `NativeRoute.routes`, indentation follows actual declarations and each
line contains its full template. A child declared `/member/:memberId` under
`/team/:teamId` prints `/team/:teamId/member/:memberId`. Named declarations add a
separate name-to-template table. Sheet options are not logged.

## Limits and deferred behavior

- Unmounted declarations hidden inside arbitrary application builders are not
  discoverable. Route-first shell configurations report on ordinary mount; they
  are separate Router scopes, not fabricated children of the root route table.
- Direct imperative routes and third-party RouterDriver internals have no compiled
  route declarations here. Existing native/framework errors remain available.
- Resolution failures get one redacted type summary; native transaction failures
  retain their existing reporting path. No duplicate exception dump is added.
- Logging is diagnostic, not a stable machine-readable trace. Router numbers are
  debug-isolate-local and restart at hot restart. They never drive reconciliation.
- Same-configuration rebuilds do not repeat the table. A newly constructed Router
  logs a new table; the feature does not make changed global initializers rerun
  during hot reload.
- Configured route literals/names are visible. Dynamic parameter/query values,
  result payloads and exception messages are absent from these opt-in messages;
  independent framework error reports retain their existing content.
- Deferred: a unified static shell graph would require a separately admitted
  declarative shell configuration API. Not admitted: executing builders/guards,
  inferring routes from arbitrary IndexedStack children, global logging toggles,
  navigation replay, native transition/progress tracing, or release telemetry.

## Result

Implemented and scoped checks passed. See [verification](verification.md) for
31 passing tests, analysis/boundary checks, actual IDE console output, native
settled navigation, reassembly, build-mode checks and explicit validation limits.
The complete existing Flutter Router audit was rechecked against the pinned Git
source before implementation; its classifications remain unchanged after this
Natively extension. No native, ABI or interaction architecture changed.

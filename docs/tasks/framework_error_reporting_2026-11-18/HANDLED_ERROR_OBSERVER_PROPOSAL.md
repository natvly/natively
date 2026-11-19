# Handled framework error observer

**Status** · Accepted on 2026-11-18 by the coordinating reviewer under the
owner's delegated approval. This decision covers the observer and migration.

## Decision requested

Admit one application observer for failures caught and owned by Natively.
Replace the current direct calls to `Zone.handleUncaughtError` for those
failures. Keep a default framework console diagnostic in all builds and migrate
the existing application and test consumers in the same change. Keep Dart's
uncaught channel available for independent application failures.

This decision concerns Dart error presentation and application observation. The
[rollback acknowledgement proposal](ROLLBACK_ACKNOWLEDGEMENT.md) separately
concerns release after verified native restoration under ADR-0035.

## Proposed public API

The following signatures are proposed for `package:natively/natively.dart`.
`runApp(Widget app)` keeps its existing signature and lifecycle.

```dart
typedef FrameworkErrorDetails = ({
  Object exception,
  StackTrace stack,
  String operation,
  String? context,
});

void setFrameworkErrorObserver(
  FutureOr<void> Function(FrameworkErrorDetails details)? observer,
);
```

Registration sets one observer per Dart isolate. A later registration replaces
it, and null clears it. It belongs to the application isolate, with the same
lifetime through hot reload and repeated `runApp` calls. A new isolate starts
with the default again. An observer runs in its registration zone, using
ordinary callback invocation. Existing reporting owners still determine when a
failure is handled and what context they can capture.

`exception` and `stack` hold the original objects received by the reporting
boundary. `operation` is the existing diagnostic label, such as `build`,
`layout` or the named callback. `context` is best-effort text and may include
widget ancestry, route, or native event information. These strings are for
diagnostics. There is no promise of stable strings or a machine-readable route
or widget schema. Existing stack frames supply any application source
locations. The report retains no live Elements, native handles or event
payloads.

Foundation already owns `reportFrameworkError` and its callers are already in
bootstrap, runtime, widgets and FFI. Extend that sink and export only the new
observer setter and details type. Keep the existing `FrameworkError` exception
type, engine reports, and runtime and navigation boundaries. The setter avoids
a new application container, per-call bootstrap options or a diagnostics bus.
A print interceptor cannot receive the original objects. Dart's error-zone
hook can receive those objects but has uncaught-error semantics. The existing
engine callbacks are internal and do not cover every framework-owned operation.

## Reporting and ownership contract

1. A managed failure boundary catches the original failure and restores its
   runtime invariants. It publishes one primary framework diagnostic at the
   existing reporting point, with the original exception, stack and available
   context. It follows its existing failure policy, such as withholding an
   invalid projection. The debugger pragmas stay at the catch sites.
2. The default console report remains available with or without an observer.
   The observer receives one structured notification after that report. Its
   result cannot mark a frame successful or change a failed operation's outcome.
   Formatting of optional context and application-provided error descriptions
   is best effort. Failure to format must leave a usable primary diagnostic and
   the original objects available to the observer.
3. Catch a synchronous observer throw and observe an error on a Future that the
   observer returns. Attach the completion listener in the registration zone
   during invocation. Print an independent secondary diagnostic for the observer
   failure with its own stack, without calling the observer for its own error
   or forwarding it to the uncaught channel. The framework does not await the
   observer. A Future returned from another Dart error zone must already handle
   or translate its own errors, consistent with Dart's Future rules. Detached
   application work started by an observer follows normal Dart error handling.
4. Avoid synchronous recursive observer invocation. A nested report still logs,
   while the active observer is skipped for that reentry. Independent failures
   can notify the observer while an earlier returned Future is still pending.
   The operation owner correlates derivatives with the original failure. For
   example, a verified navigation rollback can remain a consequence in the log
   without causing a second primary observer notification. The framework does
   not deduplicate by exception object, message, stack, or time window.
5. Public synchronous validation and initial bootstrap errors that intentionally
   throw to their caller continue to do so. A scheduled frame, a native-dispatched
   synchronous callback, or an async operation started and observed by Natively
   uses the managed boundary. A Future started by application code independently
   of that boundary still uses Dart's error channel, even when started in a
   synchronous UI callback. No replacement `ZoneSpecification` intercepts
   application errors.
6. An existing public result Future remains failed with its declared failure
   type and stack. An early or late handler of that same Future receives the
   failure. For a framework failure already emitted as a primary report, the
   result owner installs a private error listener before completion of each
   framework-returned Future that carries the failure. An ignored result then
   produces no second Zone report. The listener leaves the Future's result and
   failure intact. The primary report retains the original build failure and
   stack when the caller's result carries a generated rollback failure.
   Propagation into a new, app-owned Future follows ordinary Dart rules.
   Unreported errors carried only by a public Future, such as an
   application policy failure returned directly to the caller, retain their
   existing Dart behavior when ignored. This is scoped to already-reported
   failures, including when the framework forwards their completion to another
   Future. It does not apply to all `NavigationFailure` values.

Dart owns independent uncaught failures and the application's observer work.
Natively owns identifying, printing and observing its handled failures and
completing framework-owned operations. The platform, native transaction
protocol and disposal/release rules stay outside this API.

## Baseline and intentional differences

Pinned Flutter 3.47.2, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart baseline 3.13.2.
Flutter's `ComponentElement.performRebuild` and render-object layout catches
report through `FlutterError.reportError` and `FlutterError.onError`; the
framework's default hook presents the console report. Independent async errors
can reach Dart/engine error handling. Flutter's VM exception notification
pragma provides debugger visibility at caught throw boundaries. Natively
would adopt the distinction between handled and uncaught channels.

This is a Natively API without a Flutter source-compatibility claim. The
proposed payload retains the Flutter precedent of exception, stack and
context, using text context and an operation label. Flutter's library
metadata, diagnostics-node model, stack filtering/demangling, information
collectors and `silent` flag are outside this proposal. Flutter's observer can
replace console presentation, be disabled entirely and surface a throw from
the handler. Natively would keep its default console report and contain
observer failures. The existing projection and recovery policy remains in
effect. This proposal introduces no error widget.
[Pinned Flutter reporting implementation](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/foundation/assertions.dart)
[Flutter error handling guide](https://docs.flutter.dev/testing/errors)

## Migration

- Apps with default behavior continue to receive the framework console report.
  Apps collecting handled framework failures in `runZonedGuarded` or
  `ZoneSpecification.handleUncaughtError` move that collection to
  `setFrameworkErrorObserver`. Keep their uncaught handler for independent
  application failures. This is a change in diagnostic routing with no change
  to result Future types or synchronous caller contracts.
- The imperative ingress example counts errors from framework-owned link
  ingress in `navigation_imperative_ingress_main.dart`. The cold policy
  example captures a framework-owned async route guard failure in
  `navigation_cold_policy_error_main.dart`. Both need the new observer when the
  migration is approved. Each still needs its existing native acceptance
  criteria. The sheet retirement example forwards its own Future listener
  explicitly to the uncaught hook. That is application-owned forwarding.
- The bootstrap tests use a custom Zone for both handled diagnostics and
  independent async application failures. Migrate handled assertions to the
  observer and retain independent async assertions in the Zone. The FFI event
  and lazy-range bridge tests and Navigator refresh tests that expect managed
  reports through a Zone need the same migration. Search found no Sentry or
  Crashlytics runtime setup in the checked packages/examples. Third-party
  observers outside this repository were not audited.
- Update the public surface and migration documentation with the change after
  tests pass. Given the diagnostic-routing change and new public API, record the
  owner-approved contract before implementation and complete the admission
  checks. The rollout must retire managed-error Zone forwarding in the same
  change. Running both sinks would preserve the known duplicate/fatal path.

## Evidence and implementation gate

The production reporter's three-case Dart VM probe is recorded in the
[coverage report](README.md#error-zone-observer-boundary). A consuming
custom Zone received the original objects once and the VM exited 0. A custom
Zone forwarding that notification produced a second generic report and exit
255. Dart documents the inability of Future errors to cross distinct error
zones. [Dart Zone contract](https://api.dart.dev/dart-async/Zone/errorZone.html)

An isolated Dart 3.13.5 probe exercised the proposed callback and return
shape without changing the package API. It delivered the identical error and
stack in the registration zone. Three real diagnostic emissions, including
one nested during observer invocation, produced two observer calls. A
synchronous observer throw and an error on its returned Future reached the
secondary sink, while the only Zone notification came from an independent
application Future. This validates the Dart callback mechanics. Integration
and public API tests remain outstanding.

The current routed push and replacement regressions exposed a separate
duplicate from the existing navigation result wiring. Each returned Future
after async policy forwarded an already-reported rollback without installing
the private listener used for direct pushes. The correction reuses the
existing classification when completing those Futures. Both fixtures now keep
unreported async policy errors observable and preserve late access to the
reported rollback outcome. This correction leaves the public observer and
the rollback acknowledgement decisions pending.

Before admission, test the public callbacks through mounted build, layout,
native dispatch, and owned async policy failures in a forwarding Zone. The
Zone must see zero managed notifications and still see unrelated app failures.
Verify unchanged original throw-site stacks, context fallback, actual outcome
of bad frames, no-listener and late-listener operation Futures, independent
unreported Futures, an observer that throws or returns a failing Future,
synchronous reentry, observer replacement/clear, reload and restart behavior,
and one report per actual failed attempt. Verify debugger behavior separately.
The pending native rollback and Android/staged iOS recovery checks are distinct.

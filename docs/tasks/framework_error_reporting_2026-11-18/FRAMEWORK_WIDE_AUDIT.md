# Framework error boundaries against pinned Flutter

## Verdict

The exercised framework-owned failure paths meet the core diagnostic
expectation: the observer receives the original Dart exception and throw stack,
the console identifies the operation and available context, and a handled
failure stays out of the application's uncaught channel. Independent
application work keeps its Dart error policy. The broader Flutter-standard
acceptance criterion remains open. Runtime teardown can still compress causes,
native commit rejections can return a status without an original native cause,
and the navigation continuation audit has remaining fault-injection gaps.
Natively's committed-projection recovery is an intentional platform contract.

## Boundary audit

| Boundary | Pinned Flutter behavior | Natively owner, evidence and limits |
| --- | --- | --- |
| Build and state lifecycle | `ComponentElement.performRebuild` reports widget build and child reconciliation failures, including an available creation location. It substitutes `ErrorWidget` and can rebuild on fresh input. Direct invalid `setState` calls are programmer errors. | Element and the dirty queue retain the original exception, stack and innermost available configuration. Bootstrap reports the ancestry, route context and managed-debug creation location. The engine withholds the invalid native projection and the dirty queue allows recovery on matching fresh input. The Android replay uses an actual scheduled build. `State.setState` retains its synchronous misuse errors and Future check. |
| Layout and native measurement | `RenderObject.layout` reports the render object, applied constraints and original Dart stack. Corrected input can relayout the object. | LayoutOwner retains the failing node. Bootstrap associates exact route layout ownership before formatting optional context. The report can add the widget owner and creation site when discoverable. The approved measurement exchange adds the native operation, failing record and available platform reason while preserving the status. Real UIKit and Android fitting failures and corrected fitting were already verified. |
| Projection and commit | Flutter reports framework or rendering failures before the invalid result draws. Its rendering pipeline has no corresponding native mutation acknowledgement or release lease. | NativeControlRoot diagnoses the failed refill admission and correlates unchanged duplicate evidence. Its verified Chat replay reported the candidate creation site. Engine retains the committed tree on rejection. A transport error remains the primary cause even if the existing failure handler also throws. Rejected rollback acknowledgement uses the same diagnostic sequencing. Generic host commits still have cases with status-only attribution. |
| Bootstrap, scheduled work and restart | `runApp` schedules work, scheduler callbacks have an owned reporting boundary, and the VM keeps original uncaught policy for independent work. | Host admission and explicitly synchronous failures propagate. Application configuration, layout, attach and completed-frame failures have managed phases. Runtime closes ingress before host reset and releases elements only after successful native release. Existing tests exercise retry and restart. Grouped event teardown and explicit close can still aggregate original causes into a new error. |
| Native events, gestures and listener callbacks | `PlatformDispatcher` invokes pointer delivery in its registration Zone. Gesture callbacks report synchronous failures. `ChangeNotifier` catches each listener separately and continues; Flutter's ScrollController inherits that behavior. | FFI owns decoding and synchronous delivery in its registration Zone. Engine owns dispatch to the registered native control and reports event, node, available ancestry and creation metadata. Invalid UTF-8 names and malformed root environment packets report without applying invalid state. Both Natively listener owners report the original throw and continue their existing iteration. Android verified the tap, notifier and later input. |
| Framework-owned and application-owned asynchronous work | `FlutterError.onError` is the framework report hook. Independent uncaught errors follow the Dart Zone and root-isolate `PlatformDispatcher.onError` policy. Flutter's scheduler handles each owned frame callback. | Routed startup, refresh, app-link policy, image state delivery and deferred text reveal already have owning catches. The framework observer receives only managed failures and protects the primary report from failures in the observer itself. The live Android probe proved that a void native callback's independent Future reaches the application's Zone after the FFI correction. Natively retains its always-on primary print and contained observer behavior. |
| Navigation | Flutter reports destination build and layout as ordinary framework failures. Caller-owned route Futures remain separate from the frame error hook. | Mounted navigation associates the exact preparation failure, retains native ownership until matching acknowledgements, and rejects the caller's result with transaction information. Already-reported preparation outcomes avoid a duplicate uncaught completion. An independent policy failure can still propagate to its caller. Prior live UIKit rollback, staged UIKit and Android recovery evidence remains applicable. Scope-specific Android abandonment and untested private result continuations remain open. |

## Confirmed gaps corrected here

- Foundation `ChangeNotifier` and widget-layer `ScrollController` let one
  synchronous listener throw out of their loop. Each now reports its own error
  and stack and visits the later listeners. Existing duplicate-registration,
  removal and controller disposal semantics continue to apply.
- The FFI event bridge used to decode the event name outside its catch. An
  invalid UTF-8 name crossed the callback ABI without a framework report.
  It now reports at decode with the node ID, and a subsequent event still
  dispatches. Bootstrap now sends malformed root environment packets through
  that same reporting boundary before any state is applied.
- Native invocation previously inherited the invoker's Zone. A real Android
  gesture created its independent Future in the VM root Zone despite app
  bootstrap under `runZonedGuarded`. The two existing FFI ingress owners
  enter their captured registration Zone synchronously. Scalar range
  preparation still returns the same ABI result. A method-value invocation
  from a different Zone now verifies both paths independently of Android.
- A throwing diagnostic type lookup could replace a native callback's original
  error. An explicit bootstrap regression reproduced that replacement. The
  existing type-description helper now falls back. Bootstrap also reuses the
  approved creation reader for available build, layout and event widget owners.
  Context stays optional and the throw stack identifies the failure location.
- A throwing commit-failure handler used to replace the real transport
  rejection. Engine reports the managed rejection before the cleanup report,
  with both stacks. A direct flush still throws its original rejection and
  separately reports the cleanup. The regression verifies snapshot retention
  and a successful retry. The native commit and rollback state rules are unchanged.

## Flutter API and ownership

The baseline is Flutter 3.47.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e` with Dart 3.13.2. The local
Flutter 3.47.6 test runner used byte-identical pinned sources for
`ChangeNotifier`, `ScrollController` and `SchedulerBinding`. The fresh
oracle covers listener continuation for both notifier types and the
continuation of later post-frame callbacks after an error. Previous matched
oracle evidence covers build, layout, gestures and first and repeated
`runApp`. The pinned engine callback setter records `Zone.current` and
pointer delivery uses that Zone.

The notifier API classifications in [API fidelity](../../API_FIDELITY.md)
remain in effect. The change exercises the existing `notifyListeners`
behavior. ScrollController keeps its existing single-position contract.
Flutter's `keepScrollOffset`, `debugLabel`, `onAttach`, `onDetach`,
multi-position collection and position factory receive no new admission
here. This task adds no Flutter-like constructor parameter or public error API.
Natively retains its isolate-local observer, bounded textual context, native
projection retention and direct-call misuse checks. Debug creation positions
refer to construction and can predate a hot reload.
Flutter's default console dumper abbreviates reports after the first.
Natively keeps its full primary report for each distinct attempt.

Dart owns the application's error Zone and uncaught work. Natively owns
interpreting a native event, the synchronous callback boundary, the scheduled
frame and managed failure observation. UIKit and Android own input and native
presentation. Registration-Zone entry happens within the existing synchronous
FFI call, with no changed ABI, scheduling policy or native interaction.

Existing abstractions reused were the foundation reporter and runtime-type
description helper, both listener owners, both FFI bridges' captured Zones,
the bootstrap source reader and the engine's existing commit/cleanup phase
reporting. No new diagnostic protocol, scheduler or native owner was required.

[Pinned widget error reporting](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/framework.dart) ·
[Pinned notifier](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/foundation/change_notifier.dart) ·
[Pinned scheduler](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/scheduler/binding.dart) ·
[Pinned engine platform callbacks](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/engine/src/flutter/lib/ui/platform_dispatcher.dart).

## Native commit diagnostics, 12 December 2026

The bootstrap error reporter checks the active iOS tree after a navigation
rejection. An AppBar outside any Navigator gets a page ownership explanation,
a NativeApp example and widget ancestry. Debug creation metadata supplies the
source location when available. The search stops at Navigator boundaries.
The original exception, status and stack remain available to observers.
No navigation, recovery or wire behavior changes.

On the iPhone 18 Pro Max simulator, iOS 27.0, a disposable counter with
`runApp(const App())` and a bare Scaffold with an AppBar reproduced status
-20. The staged framework reported the AppBar at `lib/src/app.dart:16:21`
before the technical exception. The same screen under NativeApp displayed
its title and counter. Bootstrap tests inject -20 for both platform contexts
and -25 for the iOS context to check that advice is scoped to the evidence.

## Remaining boundaries

- A failure reported by a regular native commit may carry only a numeric status
  and translated description. The richer measurement protocol is separate.
  There is no proof that an injected successful-host-commit bookkeeping throw
  is always distinguishable from a host rejection in current engine recovery.
- The throwing event-registration rollback and grouped teardown paths need
  separate failure injection. Their existing aggregate or cleanup paths can
  hide individual causes. Preserving callback lifetime and native release
  guarantees is a prerequisite for changing recovery there.
- Cold, refresh, ordinary push and replace, app links and matched native
  rollback have evidence. Fault injection in every private routed-result and
  disposal continuation remains incomplete. An independently supplied Future
  across distinct Dart error Zones retains Dart's normal delivery rules.
- Pressing a native button caused two build attempts for the same rejected
  configuration. A second, real native button-state invalidation re-enabled
  a retained failed ancestor. The two reports had different scheduling paths.
  Reducing this retry requires deciding which invalidations make a failed
  build eligible. The existing refill correlation still deduplicates only
  repeated unchanged admission failures.
- Debug source attribution requires verified metadata and an available widget.
  Some constructor shapes and errors outside a widget owner have only the
  throw stack and phase. Native signal faults and host-language stack traces
  across the ABI are outside the managed Dart reporting contract.
- Flutter recovery widgets and a Flutter-compatible diagnostics-node API
  remain outside Natively's admitted surface. The observed native recovery
  rules preserve the committed projection and follow its native proofs.

Earlier [boundary evidence](VALIDATION.md) and the [iOS Chat source-link
replay](MANAGED_SOURCE_LINK_INTEGRATION.md) establish measurement, navigation
and projection behavior independently of the fresh tests.

## Fresh Android replay

The managed runtime was provisioned through `natively runtime repair`. A
disposable Counter project used its real Android host and native controls.
Its application fixture was `lib/diagnostic_audit.dart`, compiled by the
normal CLI command `natively run --debug -d emulator-5556 -t
lib/diagnostic_audit.dart -v`. The target was the existing arm64 Android
API 37 emulator. The driver located action coordinates in the Android
accessibility tree.

Before the registration-Zone correction, the native tap started an application
Future that reached the VM's root uncaught logger. After the correction, the
app's own guarded Zone received it. The framework observer received the
synchronous tap failure and the notifier failure once apiece. A second tap
worked. A later notifier listener ran, and the calling button callback
returned. The independent Future generated no framework report.

```text
native event "onPressed" for node 2: Bad state: audit real native tap
throw: _AuditAppState.auditTap, diagnostic_audit.dart:62:7
creation: TextButton, diagnostic_audit.dart:75:13
next native tap succeeded
listener notification: Bad state: audit owned notification
throw: _AuditAppState.initState.<anonymous closure>, diagnostic_audit.dart:49:32
later listener saw value 1, notification returned
application Zone: Bad state: audit independent application async
build: Bad state: audit scheduled build
throw: _AuditLeaf.build, diagnostic_audit.dart:131:17
creation: _AuditLeaf, diagnostic_audit.dart:115:13
```

The two creation positions resolved to the tested constructors in the actual
compiled file. Its SHA-256 was
`41800dd0cbc72b061b46742446d4f88c5442800330c1f9e86a749925d462fc3d`.
The old healthy label remained visible after rejection. The recovery action
replaced it with **Audit recovered**. The first build attempt came from
`StatelessElement.update`. The second came from the queue drain. The
instrumented replay traced `_ConfiguredButtonElement._nativeState` through
`WidgetStatesController.update`, `_styleChanged` and the existing failed-
ancestor recovery in `ProductionDirtyQueue.scheduleBuildFor`. This was a
second execution of the throwing build. The initial fixture hot reload
added a field to existing instances and briefly produced a separate null
field diagnostic. A clean launch established the final evidence.

## Checks

- The eight new or strengthened regressions failed before their respective
  corrections. They cover both listener owners, name decoding, both bridge
  Zones, environment packets, native callback context and commit cleanup.
- 64 focused notification, ingress and engine tests passed. The separate
  487-test lifecycle, layout, measurement and navigation selection passed.
  Both selections include the range bridge tests.
- Full bootstrap produced 102 passes and 42 failures. All 42 failure names
  matched the earlier [named baseline](VALIDATION.md#all-remaining-names).
- Three Flutter oracle tests and 93 architecture and hygiene tests passed.
  Scoped analysis reported no issues.

The native fixture was uninstalled. Temporary instrumentation, runtime and
build products, captures and logs were removed after recording the evidence
above. No simulator or emulator was created.

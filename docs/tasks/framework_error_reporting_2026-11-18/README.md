# Framework error reporting

The [framework-wide audit](FRAMEWORK_WIDE_AUDIT.md) records the expanded
boundary comparison, fresh corrections, Android replay and remaining
acceptance gaps.

## Reproduction and result

The mounted bootstrap regression drives the same Dart FFI frame and navigation
event handlers used by the native host. The destination throws a deterministic
`UnsupportedError` independent of the example's icon configuration. Before the
change, provisional and authoritative metrics caused two attempts. The error
zone received the same error twice, the native readiness diagnostic was the only
console message for the transaction, and the host received no rollback
acknowledgement for transaction 3.

```text
attempts=2, errors=(Unsupported operation: destination content is invalid, Unsupported operation: destination content is invalid)
Natively navigation: preparation failed for navigator 1 transaction 3. Restoring the previous navigation state.
acknowledgements=(1)
```

The current regression verifies the equivalent console sequence below. The
full original stack follows the ancestry. Its application frames in this
fixture include `bootstrap_test.dart` and `_DestinationBuildFailure.build`.

```text
Natively build failed
Unsupported operation: destination content is invalid
Destination: page "broken-detail" (navigator 1, transaction 3, presentation 2)
Widget ancestry: _DestinationBuildFailure ← _RouteContent ← NavigationActivity ← …
Natively navigation: preparation failed for navigator 1 transaction 3. Restoring the previous navigation state.
Natively navigation: Navigation push of page presentation 2 failed during native preparation and was rolled back (transaction 3, native error -22); the previous navigation state was restored at revision 1. This followed the reported destination failure for navigator 1.
```

The bad destination builds once. The framework error observer receives the
original exception and stack by identity. Neither measured generation emits
content-ready. The rollback rejects the returned Future, including for a late
listener. The existing page stays current while the failed route awaits
native release.

The same integration fixture makes `RouteSettings.name` throw during error
description. Readiness is still withheld and the original error is still
reported once with widget ancestry. A stale settlement queues no recovery.
A rejected acknowledgement produces a separate diagnostic and leaves the
committed snapshot and failed route intact. The next requested frame sends
only the matched acknowledgement. An unrelated property write waits until
release. Matching release clears the failed route and a later push commits.

## Coverage

| Boundary | Error owner and evidence | Remaining gap |
| --- | --- | --- |
| Scheduled and native-requested build | Element captures ancestry before cleanup. Dirty queue retains the failed work. Engine and RuntimeSession report the original cause. Runtime regression checks a rejected leaf before mount, one failure and recovery after fresh input. Bootstrap regression checks a destination and ordered rollback diagnostics. | The throw stack identifies source frames. Managed debug can also identify the available widget's creation site. |
| Layout and measured configuration | LayoutOwner identifies the failing layout node. Bootstrap finds its widget owner where available. The layout regression checks original error/stack, withheld native commit, no self-retry and recovery. Engine layout-scope and invariant tests also pass. | Platform measurement failures can surface at the Dart wrapper when the native side provides only a status. |
| Reconciliation and scheduling | ProductionDirtyQueue and LayoutOwner avoid redundant wake-ups while draining their own work. Runtime regression exhausts the build budget once, then recovers after reassembly. | Explicit synchronous callers still receive the thrown error. |
| Native event, application callback and FFI ingress | The engine handles synchronous event callback failures per event, with widget and node context. FFI reports exceptions from dispatch outside the engine and returns failure for a throwing range callback. Bootstrap and both FFI bridge tests pass. | An independent application Future, including work started by an async button callback, belongs to Dart's error handler. The bootstrap regression checks both async cases. |
| Initial and repeated app configuration | `runApp` synchronously admits the host, then the existing dirty queue applies the selected app in a managed frame. Fixtures cover first build, layout, commit and attachment failures, coalesced and reentrant requests, identity retention, initial environment, reassembly, and restart before the frame. | Initial attachment rejection retains the committed registry while readiness stays withheld. A later frame can retry attachment. |
| Native commit and reload/restart | The engine reports scheduled commit rejection before acknowledging a frame. Tests check snapshot retention, direct error propagation, and retry. Restart stops ingress and retains resources after reset rejection. Synchronous admission failure and cleanup reset failure preserve separate error and stack objects, and fresh bootstrap succeeds. | Explicit teardown still aggregates failures. The bootstrap event teardown adapter also aggregates failures within that stage. |
| Framework-owned async operations | App-link ingress and Navigator own policy and lifecycle errors. Image event delivery and deferred TextField reveal use the framework reporter. A failed reveal preserves focus and retries on a fresh check. | Some Navigator continuations and application listener paths remain outside the fault-injection coverage. |
| Navigation preparation and recovery | Live UIKit preserves the committed Dart route until verified restoration and release. Exact layout ownership supplies failure correlation even when optional Element diagnostics throw. Fresh corrected input recovers supported pre-begin preparation on staged UIKit and Android. A keyed same-slot replacement can abandon a failed never-ready initial page in the approved UIKit stage. | Android persistent preparation requires explicit session reset. The UIKit abandonment applies to the bounded one-page case. See the [reviewed scope](PRE_BEGIN_RECOVERY_PROPOSAL.md). |

## Ownership and baseline

Existing abstractions inspected include Element inflation/rebuild,
ProductionDirtyQueue, LayoutOwner, NativelyEngine, RuntimeSession,
FfiEventBridge, NavigationTransactions, and the command-only acknowledgement
path already used by retiring navigators. The failure records carry throw-time
context across these boundaries. Foundation's existing report function owns
the application observer. A dedicated setter is necessary because the Dart
uncaught channel cannot distinguish observation of a handled failure from
application policy for an uncaught error. The original ABI statuses cannot
express the underlying cause of a generic platform fitting rejection. A
versioned optional output adds that cause to the existing synchronous
measurement exchange. The transaction owner still uses the existing native
acknowledgement and release protocol.

Dart owns application configuration, State and independent async work.
Natively owns framework flush failures, publication eligibility and presentation
proof handling. UIKit and Android retain the last committed native projection
and own actual restoration, detachment and release. The live UIKit owner
publishes a provisional sample and an authoritative first-appearance sample.
An already failed projection cannot become ready before
`viewIsAppearing` returns. The existing UIKit host then restores the previous
projection and reports settlement. The Dart transaction suppresses further
build and readiness work for that failed preparation while awaiting native
proof. The platform predicate maps this specific lifecycle to Dart. The UIKit
publication staging branch returns before the appearance readiness check and
allows readiness in a later staging revision. Android accepts `contentReady`
and `begin` through its command lifecycle and has no corresponding synchronous
appearance check. Those paths retain metrics-driven recovery.

Flutter API verified in the pinned framework source: `FlutterError.reportError`,
`FlutterError.onError`, `FlutterErrorDetails`, `ErrorWidget.builder`, and
`@pragma('vm:notify-debugger-on-exception')` at representative framework
boundaries. Flutter baseline is 3.47.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e` (Dart 3.13.2). The host oracle ran
on the installed Flutter 3.47.6 end to end. The selected framework and test
binding sources matched the pinned commit byte for byte.

| Boundary | Flutter host oracle | Natively evidence |
| --- | --- | --- |
| Build | `EXCEPTION CAUGHT BY WIDGETS LIBRARY`, original bad state, throwing `BrokenBuild.build` source and widget creation site. Flutter substitutes ErrorWidget and a valid rebuild clears it. | Original exception and stack, widget ancestry, route and native identifiers when available, then verified native restoration. The invalid projection remains withheld and a later healthy push succeeds. |
| Layout | `EXCEPTION CAUGHT BY RENDERING LIBRARY`, original bad state and `LayoutProbeBox.performLayout` source, `BoxConstraints(w=80.0, h=20.0)`. Corrected layout resolves 80 × 20. | Failing layout type, ancestry and applied constraints where accessible, original stack and committed snapshot retained. The native fitting path contributes exact operation, record, status and available request constraints. |
| Callback | `EXCEPTION CAUGHT BY GESTURE`, original tap callback stack and a subsequent successful tap. | The synchronous native event owner reports node, event and widget ancestry and continues buffered dispatch. Independent application Futures still follow Dart's Zone policy. |
| First and repeated `runApp` | Both calls returned before the invalid application built. `FlutterError` received the build error at its source. `ErrorWidget` appeared, and a corrected application recovered. | Both calls return after admission. The managed frame reports application failures. The first failed build creates no native application registry entries, and repeated failure retains the committed native root. A corrected request rebuilds the same session. |

Intentional deviations are committed-projection retention under ADR-0035,
Natively's isolate-local observer and operation/ancestry text, and application
source attribution from captured stacks and optional managed-debug creation
metadata. ErrorWidget substitution is outside the admitted surface. A VM Service probe with exception
pause set to `Unhandled` stopped at the original rejected leaf's creation
source, then paused three more times on propagation. The framework observer
still reported once and the process continued. Debugger pause multiplicity and
logcat's truncation of long console messages differ from intact original
stack objects delivered to the observer. No Flutter-conformance API was
added. [Flutter error handling](https://docs.flutter.dev/testing/errors)

### Repeated app submission from an application Timer

On Android API 37 before the lifecycle amendment, an application-owned
Timer called `runApp` a second time with a widget that requested button
fitting against a deliberately stale native metric context. The pre-amendment
bootstrap updated the root synchronously, so the original
`NativelyHostException(-104)` bubbled through the Timer. Because the fixture
had no catch, the VM emitted an uncaught error. The application supplied the
Timer and the app configuration. The framework itself invoked the failing
build. Flutter prepared the equivalent Timer's app in a scheduled frame and
reported its failure through `FlutterError`. This established a lifecycle
gap in Natively. The accepted ADR-0008 amendment schedules initial and
repeated app configuration through Natively's existing managed frame. It
does not intercept errors independently thrown by a Timer, and synchronous
host admission still propagates directly to its caller.

## Validation

The Dart destination test injects the existing wire events and verifies
publication, readiness, command rejection and recovery. Independent iOS
XCTest cases cover UIKit's preparation and restoration; Android device runs
exercise the production measurement bridge and amended application lifecycle.
The [validation record](VALIDATION.md) has test names, native evidence,
debugger results, and the failure sets compared with HEAD and the
pre-amendment checkout.

Deferred behavior includes in-session Android abandonment and broader
staged UIKit retirement. Error-widget substitution remains unadmitted.
Native glyph attachment remains with its platform owners.

## Independent review follow-up

The Android Chat log showed that diagnostic inspection could replace a real
layout error with `Native item NativeNodeId(5) has no Dart layout node`.
`NativeControlElement.layoutNode` intentionally rejects access for native-owned
geometry. The bootstrap owner lookup now checks the existing ownership flag
before inspecting a layout node and still traverses the element's descendants.
If context inspection fails, the diagnostic falls back to the layout node type
and reports the original exception and stack.

The hosted AppBar regression failed before the fix with the same secondary
diagnostic (`NativeNodeId(3)` in the fixture). It now publishes one diagnostic
for the independent layout failure and preserves the committed projection.
A second fixture makes the layout getter unavailable only while building the
diagnostic and verifies that the original exception and stack are still reported.
These fixtures exercise Dart and FFI. The original Android app run came from
the concurrent Chat session. This session did not rerun the app on Android.

### Dart Zone behavior before the observer migration

A separate Dart VM process invoked the production reporting function under
three conditions:

| Mode | Observed output and exit |
| --- | --- |
| Default zone | One `Natively layout failed` diagnostic with its stack and exit 0. |
| Custom handler that consumes the notification | One Natively diagnostic. The handler received the identical error and stack objects once. Exit 0. |
| Custom handler that forwards to its parent | One Natively diagnostic and one observer notification. The root then printed `Unhandled exception` for the original error and the process exited 255. |

The old framework reporter invoked a custom Dart uncaught handler, whose
forwarding policy belonged to the application. This is historical evidence.
The current reporter prints one diagnostic and forwards the original objects
to the optional `setFrameworkErrorObserver` callback in its registration
Zone. Managed errors now bypass `runZonedGuarded` and
`ZoneSpecification.handleUncaughtError`. Applications relying on those hooks
for managed failures must migrate their collection. Independent application
errors keep their Dart policy. A Future returned from a different Dart error
zone must handle or translate its own errors. The asynchronously routed push
and replace regressions verify a single primary build report, a failed result
available to a late listener, and a separate route policy failure that still
reaches the application's Zone when ignored.

The coordinating reviewer approved the [observer](HANDLED_ERROR_OBSERVER_PROPOSAL.md),
[optional native reason](NATIVE_MEASUREMENT_REASON_PROPOSAL.md), and
[rollback acknowledgement](ROLLBACK_ACKNOWLEDGEMENT.md) under the owner's
express delegation. The corresponding ADR amendments record those decisions.
This report records implementation and verification evidence for independent
review. [Dart Zone error-handler contract](https://api.dart.dev/dart-async/Zone/handleUncaughtError.html)

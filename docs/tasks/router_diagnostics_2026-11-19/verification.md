# Verification — 19 November 2026

## Automated checks

- 31 passing tests across router_diagnostics_test.dart, router_location_test.dart,
  router_policy_test.dart and router_mounted_test.dart.
- Targeted analysis: no issues. Changed Router/test formatting: clean.
- Architecture validator: 12 packages, zero violations. Scoped whitespace: clean.
- CLI no-assert run, profile-flag/no-assert run and compiled Dart executable: all
  zero stdout bytes with debugLogDiagnostics enabled, resolve and didCommit called.
  This verifies assertion gating and AOT quiet behavior, not a native profile build.
- Available verification SDK: Dart 3.13.5. The repository prefers canonical
  Dart 3.13.2; an exact-version rerun was not performed.

The six diagnostic tests independently assert literal tree formatting; nested
leading-slash templates; declaration order despite static matcher precedence;
page/modal/sheet labels; names; no discovery builder/guard calls; redacted dynamic
values; disabled mode beside enabled mode; synchronous and async outcomes;
original exception preservation with one summary; throwing sink isolation;
root/nested/direct shell marker scope; distinct router IDs; and no table replay
on retained configuration update. Existing router tests cover native fake
settlement, query-only State retention, policy loops and generation behavior.

## Normal Natively IDE run

Generated a disposable app via natively create in /tmp/router_diagnostics,
using a snapshot of the current framework. A separate VS Code window launched
with the Natively debug type and F5. Used the existing iPhone 17 Pro Max simulator
C98FF603-AE01-4A79-B357-B2595944B992, iOS 26.4, which was shutdown before this task.
No simulator was created or cloned. The owner's running Chat session/device was
not stopped, restarted or edited.

The IDE Debug Console visibly displayed:

```text
flutter: [Natively.Router] Router #1 configuration
Default location: / (template; values omitted)
Full paths for routes:
├── / [page]
├── /chat/:id [page]
│   └── /chat/:id/details [page]
└── /new-chat [sheet]
Names → full paths:
  home → /
  chat → /chat/:id
  details → /chat/:id/details
```

A test found an initial diagnostic self-lookup defect. The corrected version reads
only the ancestor inherited scope. After full relaunch of the disposable generated
app, the IDE console visibly showed:

```text
flutter: [Natively.Router] Router #1 scope: root Navigator
flutter: [Natively.Router] Router #1 go matched / (requested)
flutter: [Natively.Router] Router #1 committed / (revision 1)
```

The generated dependency snapshot needed a full relaunch to pick up this source
correction; a restart of the earlier run still showed the old diagnostic label.
That earlier output is not presented as corrected acceptance evidence.

After the owner returned to their Chat editor window, no further IDE interaction
was attempted. Connected only to the disposable app's VM service and requested
normal NavigatorState.goPath to /chat/42?token=hidden. Its stdout reported:

```text
flutter: [Natively.Router] Router #1 go matched /chat/:id (requested)
flutter: [Natively.Router] Router #1 committed /chat/:id (revision 2)
flutter: [Natively.Router] Router #1 go matched / (requested)
flutter: [Natively.Router] Router #1 committed / (revision 3)
```

Between those operations, ext.flutter.reassemble preserved the exact committed
URI and printed zero configuration blocks. This is actual runtime reassembly
and native settled navigation evidence, not changed-code hot reload or exhaustive
navigation acceptance. Query and parameter values were present in the private
verification query but absent from Router stdout.

## Scope and cleanup

Native console verification covers this iOS 26.4 generated app. Android runtime
console output, native profile builds, a full changed-code reload/restart matrix,
and mounted real-device shell branch navigation were not separately exercised.
Shell scope identification is covered by mounted framework tests using the same
explicit direct branch marker as production; no native behavior was introduced.

Stopped only the disposable run, uninstalled its app, and returned its existing
simulator to shutdown. No raw traces, recordings or screenshots were created.
The temporary VS Code window may remain open without a live debugger; it was not
focused again once the owner resumed using their editor. No commits or pushes.

Removed the generated app/SDK/build directory (196 MB), mode-check executable
(5.5 MB), and disposable Dart verification scripts after capturing these compact
results. Confirmed the disposable runner/debug service processes had exited.

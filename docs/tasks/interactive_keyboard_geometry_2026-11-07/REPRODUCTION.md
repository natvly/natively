# Interactive keyboard geometry reproduction

The scheduling probe uses the existing RuntimeSession/engine and runs with:

```sh
dart test test/unit/interactive_keyboard_geometry_scheduling_test.dart
```

The earlier 49-test combined invocation is retained in the
[Chat continuation report](../chat_example_2026-11-07/CONTINUATION_VALIDATION.md) and
its historical evidence log. It demonstrates ordering/coalescing and reversal, not continuous
keyboard latency in the actual Chat app. Reused native keyboard guide evidence
remains under docs/tasks/interactive_keyboard_geometry_2026-11-07/evidence/native-keyboard/.

The independent UIKit source is [Probe.swift](evidence/native-keyboard/Probe.swift);
its unchanged JSONL is platform evidence from the already approved iOS target.
It is not a production observer or proof of integrated motion latency.
Use only an existing approved free device; do not create or clone devices.

The fresh 16-test AppBar/keyboard run is retained in the
[implementation log](../app_bar_supplementary_content_2026-11-07/evidence/implementation/header-keyboard-regressions.log).
It remains scheduling/retention evidence, not integrated motion acceptance.

## Actual-application commit-initiated dismissal

The [fresh findings](INTEGRATED_FINDINGS.md) and
[provenance ledger](evidence/commit-dismiss/PROVENANCE.json) identify exact sources,
logs and traces. These archived before-correction checks **failed motion**, despite endpoint passes.
The [implemented correction](ACKNOWLEDGED_FOCUS.md) and
[fresh actual application evidence](../chat_example_2026-11-07/ACKNOWLEDGED_FOCUS_VALIDATION.md)
record the current passes separately.
The disposable entry calls the retained editor's existing FocusNode once when a
real native key adds the marker. It returns the original materialization result
and forwards its hooks; it does not simulate keyboard motion. The observer is
read-only instrumentation, not part of the application or production framework.

Prepare the archived entry as a temporary `.dart` file and the observer as a
temporary simulator dylib; build the already-configured Chat simulator application:

```sh
cp docs/tasks/interactive_keyboard_geometry_2026-11-07/evidence/commit-dismiss/chat-commit-main.dart.txt /tmp/chat-commit-main.dart
xcrun --sdk iphonesimulator clang -arch arm64 -mios-simulator-version-min=16.0 \
  -dynamiclib -fobjc-arc -framework UIKit -framework QuartzCore \
  docs/tasks/interactive_keyboard_geometry_2026-11-07/probes/observed-motion/KeyboardTrace.m \
  -o /tmp/KeyboardTrace.dylib
cd examples/chat
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/chat-reader-observed-derived \
  CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64 \
  FLUTTER_TARGET=/tmp/chat-commit-main.dart build
```

Install only onto the approved free iOS target. Reuse the disposable external
Control test project, with the exact archived newest/older driver source. The
historical project path is a prerequisite, not a checked-in project or promise
that it survives temporary-file cleanup. Its original invocation is retained in
each driver log. Do not modify owner Xcode projects to recreate it.

```sh
xcodebuild test -project /tmp/natively-chat-ui/Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -collect-test-diagnostics never \
  -only-testing:ControlTests/ControlTests/testChatDismissInsideCommit \
  -resultBundlePath /tmp/chat-commit-reproduction.xcresult
```

Use `testChatOlderDismissInsideCommit` for the history variant and a distinct
result bundle. Require a visibly open keyboard before the key tap. Inspect the
actual presentation trace, not only the endpoint assertion. Restore a normal
`FLUTTER_TARGET=lib/main.dart` build afterward. Use the current approved production implementation for fresh runs and the archived
source snapshot/driver in Chat evidence/remaining/acknowledged-focus. The historical
probe candidate is withdrawn; these commands do not install a scheduling wrapper.

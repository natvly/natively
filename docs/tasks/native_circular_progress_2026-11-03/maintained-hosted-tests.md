# Maintained hosted progress observers

The two progress methods in
[`RunnerTests.swift`](../../../examples/counter/ios/RunnerTests/RunnerTests.swift)
are task-owned regression tests. The existing RunnerTests target already compiles
that file and provides `NativeSequenceFrameObserver`; no project or signing edit
is needed for source registration. Their required application fixture is the
already tracked
[`lib/circular_progress_main.dart`](../../../examples/counter/lib/circular_progress_main.dart).
It supplies four initial indicators, Overflow, Navigate/Return, Remove / insert,
search presentation and the `Next value` reload marker. Personal Counter source
and assets are not dependencies of these tests.

## Explicit execution setup

Both methods skip immediately unless their individual environment variable is
`1` **inside the XCTest process**. Merely exporting a shell variable does not
guarantee Xcode forwards it. In a disposable application checkout, configure the
Runner scheme's Test action Environment Variables (or the generated test run
configuration's `EnvironmentVariables` dictionary), enabling only the selected
test's flag:

| Test method | Required variable | External work |
| --- | --- | --- |
| `testCircularProgressVisibilityAcrossNativePresentation` | `NATIVELY_PROGRESS_VISIBILITY=1` | Build the progress fixture; the observer drives native callbacks itself. |
| `testCircularProgressLifecycleInspection` | `NATIVELY_PROGRESS_VM_LIFECYCLE=1` | Build the progress fixture and attach the managed runtime's VM-service tooling for actual reload/restart. |

Build the debug application through the managed Natively runtime with target
`lib/circular_progress_main.dart`, preserving that target in the Xcode test build
configuration. Select an explicitly identified, already approved simulator and
disable parallel testing. Run one method at a time, for example from the prepared
disposable copy's `ios/` directory:

```sh
xcodebuild test -workspace Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination "platform=iOS Simulator,id=$EXISTING_APPROVED_SIMULATOR_ID" \
  -derivedDataPath /tmp/natively-progress-review-visibility \
  -parallel-testing-enabled NO \
  -only-testing:RunnerTests/RunnerTests/testCircularProgressVisibilityAcrossNativePresentation
```

For lifecycle inspection, select its method instead and use a separate derived
data directory. Wait for `PROGRESS_VM READY`, change only the disposable fixture's
`Next value` label to `Next value reload`, then perform actual hot reload. Wait for
`PROGRESS_VM RELOAD_RETAINED` before hot restart. Completion requires
`PROGRESS_VM RESTART_RELEASED`. The test has a 180-second bound; starting it without
the external driver is an invalid acceptance setup. Restore the disposable label
after the run. Never modify the owner's application to supply this handshake.

The visibility observer has bounded fixture waits and checks animation against
native attachment/visibility across overflow, navigation, search and removal.
These hosted observers do not establish actual pointer input or VoiceOver
acceptance; those are distinct evidence categories.

## Historical evidence and current validation

[`reference/ProgressLifecycleTests.swift`](reference/ProgressLifecycleTests.swift)
retains the original captured observer unchanged. The historical
[`reference/README.md`](reference/README.md) describes its original external setup;
its raw source predates these opt-in guards. Do not replace the maintained test
file with that archive for an unattended run.

The 7 November repository review checks Swift syntax, fixture availability and
existing source registration. It does not rerun hosted tests, VM-service actions,
simulators or physical devices. Existing progress runtime captures remain reused
evidence with their original acceptance limitations.

Test application decisions as Dart logic, then run the actual screen on each host your app ships. Work through this checklist after [running your first app](/getting-started/).

## Check application logic first

Move decisions such as filtering, field validation and route permissions into Dart functions when you need to exercise them independently. With a Dart `test` development dependency, put tests under `test/` and run them from the app directory.

```sh
natively pub add --dev test
natively analyze
natively test
```

Start with one failing input and one valid input for the [profile editor](/forms/). For the [guarded route](/contracts/router-policy/), check signed-out redirect, signed-in access, and that the sign-in path stays reachable. Use the [CLI reference](/contracts/cli/) when the local SDK or dependency resolution differs from your build machine.

## Run the native interactions

Open the same app source on iOS and Android. Use a real device for capabilities that depend on hardware, installed input methods or actual assistive technology.

| Screen | Act | Observe |
| --- | --- | --- |
| [Profile editor](/forms/) | Type with a composing keyboard, press Next and submit invalid text | Focus moves predictably, composition continues until the native editor finishes it, and invalid entries get a visible response. |
| [Reading list](/scrolling/) | Tap Top, interrupt it with a drag, then rotate | The gesture takes over and viewport padding still fits the new orientation. |
| [Note search](/search/) | Search, choose a result, close and reopen | The selection is actionable and reopening uses the intended retention policy. |
| [Tabs](/tabs/) and [sheets](/contracts/native-sheets/) | Switch sections, return from a detail, and cancel a sheet | The active tab is correct, state is retained where intended, and cancelling does not submit a result. |
| [Image card](/text-and-images/) | Load the asset, then force a failed request | The card keeps its size, labels convey the same information, and the fallback is meaningful. |

Repeat with larger text, both appearances, a narrow window, and VoiceOver or TalkBack. Check platform fallbacks on the oldest OS you ship. Record the host OS, app SDK snapshot and steps so failures are reproducible.

## Exercise the build you will ship

Reload first to check state retention. Restart to check clean initialization and then rebuild for native code, configuration or assets. Use **debug** artifacts for development and an appropriately signed distribution build for release. Run the same critical flows against the build you distribute, especially deep links and platform permissions. See [CLI build targets](/contracts/cli/#build-a-distribution-artifact) and [Platform and versions](/compatibility/).

Follow the [Android signing](/contracts/cli/#sign-an-android-app-bundle) or [iOS signing walkthrough](/contracts/cli/#export-a-signed-ios-app), then [verify production domain associations](/navigation/#verify-production-universal-links-and-app-links).

## Replace a service in a headless test

Save this sample as `test/clipboard_backend_test.dart` after adding the `test` development dependency. Run `natively test test/clipboard_backend_test.dart`. The fake implements the same synchronous `ClipboardPlatformService` operations as the device backend. Assert that a plain-text value round-trips and another format returns null. Reset `Clipboard.instance` after each test. Exercise the real pasteboard and its permission prompts separately on devices.

{{test:clipboard_backend_test.dart}}

### Start a headless bootstrap fixture

Use `package:natively/testing.dart` from tests that need to start an app using custom bindings. These helpers target integration fixtures with a fake runtime adapter and host bindings. In application unit tests, test decisions directly as shown above. The repository's bootstrap suite is a working fixture you can run from a checked-out SDK:

```sh
dart test packages/natively/test/bootstrap_test.dart --name 'configured button context bootstrap'
```

1. Install fake `bindings` and `adapter` through `setBootstrapTestOverrides` before calling `runApp`. Give the fixture a `viewportSize` if the assertion depends on available space.
2. Supply a deterministic `measurementService` when testing native-sized controls. The configured-button integration test counts context queries and fits first, then checks that an unchanged environment does not trigger another measurement. A fixture can also inject `clipboardService`, an initial `environmentSnapshot`, or link delivery using `IngressBridgeBindings` and `linkConfiguration`.
3. Drain the adapter's scheduled work. Use `activeSessionForTesting` to inspect the created `NativelySession`. Call `close` if the test owns that session and use `clearBootstrapTestOverrides` in teardown to clear the test services and restore defaults.

`IntrinsicMeasurementService` supplies host measurement results for content such as paragraphs and controls. `CachedIntrinsicMeasurementService` and `MeasurementCache` support reusing equal requests. `FfiMeasurementService` is the host integration implementation. Prefer a deterministic service for test geometry and check real wrapping, font scaling and control fitting separately on iOS and Android. The fixture does not render native UI.

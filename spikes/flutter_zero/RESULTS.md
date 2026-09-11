# Flutter Zero Spike Results

**Status:** COMPLETED

**Gate:** PASSED WITH ACCEPTED LIMITATIONS

## Revisions

```text
Flutter Zero remote: https://github.com/knopp/flutter_zero.git
Flutter Zero revision: 851a7be53b09c99a7ca52a5f32e5b627592ba1de
Flutter tooling version: 3.48.0-0.4.pre (master)
Flutter tooling upstream revision: bea08b59e4d67d3deefe621b669bbcda3b396fe3
Flutter engine: 4d75e2f08def56953383c330651a2101544b8836
Dart SDK: 3.14.0-95.1.beta
Date tested: 2026-09-10 / 2026-09-11
Tester: Bin Emmanuel & Antigravity Agent
```

## Environment

```text
macOS: 26.6.2 (25G83)
Xcode: 26.3 (Build 17C529)
iOS simulator: iPhone 17 Pro Max (4BEEB407-A469-4FAA-B653-C564FC7BBD3B)
iOS physical device: Bin Emmanuel’s iPhone (new) (00008120-000C4CA61168C01E, iPhone 14 Pro Max, iOS 26.6.1; verified live via task-534)
Android SDK: 36.0.0 (/Users/binemmanuel/Library/Android/sdk)
NDK used for build: 28.2.13676358
Other installed NDK: 27.0.12077973
JDK: OpenJDK Runtime Environment 21.0.6+-13391695-b895.109 (/Applications/Android Studio.app/Contents/jbr/Contents/Home)
Android emulator: Pixel_9_Pro (emulator-5554, Android 16 / API 36)
Android physical device: None attached
```

## Results

| Capability | iOS | Android | Notes |
|---|---|---|---|
| Debug build | PASSED | PASSED | iOS: `build/ios/iphonesimulator/Runner.app`; Android: `app-debug.apk` built with CMake `libnatively_spike.so` |
| Release build | PASSED | PASSED | iOS: `build/ios/iphoneos/Runner.app` (6.1MB AOT); Android: `app-release.apk` (16.4MB AOT) - Note: Android physical device not attached; iOS release AOT compiled and debug verified on physical hardware |
| Launch | PASSED | PASSED | Launched via `flutter run` on iPhone 17 Pro Max simulator, Pixel 9 Pro emulator, and physical iPhone 14 Pro Max (`Bin Emmanuel’s iPhone (new)`) |
| Dart -> native FFI | PASSED | PASSED | iOS: `natively_spike_set_text` -> `UILabel.text`; Android: `natively_spike_set_text` -> JNI -> `TextView.setText` |
| Native -> Dart callback | PASSED | PASSED | iOS: `UIButton` tap -> `DartCallback` via `Pointer.fromFunction`; Android: `Button.setOnClickListener` -> JNI -> C++ -> Dart callback |
| UI-thread behaviour | PASSED | PASSED | Dart `main()`, native controls, and event callbacks all run synchronously on the main platform UI thread |
| Hot reload | PASSED | PASSED | Preserves native host and Dart state; triggers UI refresh via `ext.flutter.reassemble` extension (observed: iOS sim 73ms, iOS device 174ms, Android 310ms) |
| Hot restart | PASSED | PASSED | Coordinated native reset via `PlatformDispatcher.instance.registerHotRestartListener`; Dart state reset cleanly (observed: iOS sim 95ms, iOS device 660ms, Android 117ms) |
| Native host reset | PASSED | PASSED | `natively_spike_reset()` clears native callback registrations and restores visible control state while preserving host view/controller instances |

## Threading observations

(Thread IDs and timings are observations from the test run rather than guaranteed framework behaviour).

### iOS
- **Dart `main()` thread**: `threadId = 605549`, `isMainThread = true`
- **Native UIKit creation/mutation**: Runs on `Thread.isMainThread = true`
- **Native -> Dart callback**: Enters Dart synchronously on `threadId = 605549`, `isMainThread = true`
- **Dart -> Native FFI call from callback**: Synchronously updates `UILabel` on the exact same thread (`605549`) without explicit thread marshaling or cross-thread handoff.
- **Physical Device (`Bin Emmanuel’s iPhone (new)`)**: Dart `main()`, `UIButton` taps, and `natively_spike_set_text` executed synchronously on `threadId = 1985874`, `isMainThread = true` (32 live physical taps verified, updating `Counter: 1` through `Counter: 32`).

### Android
- **Dart `main()` thread**: `threadId = 5174` (matches process ID, main thread), `isMainThread = true`
- **Native Android View creation/mutation**: Runs on UI thread (`Looper.getMainLooper().isCurrentThread`)
- **Native -> Dart callback**: `Button.setOnClickListener` invokes JNI `nativeButtonClicked` on thread 5174, calling the Dart callback pointer directly on thread 5174
- **Dart -> Native FFI call from callback**: Synchronously invokes C++ ABI, checks JNIEnv (already attached on main thread), and calls `updateTextView` on `MainActivity` without blocking.

## Reentrancy observations

Experiment performed:
```text
native event (UIButton / android.widget.Button)
  -> native callback dispatch
    -> synchronous Dart callback entry (onNativeButtonClicked)
      -> counter increment
        -> immediate synchronous Dart -> native FFI call (natively_spike_set_text)
          -> immediate UIKit / Android View text update
```

**Result:** The synchronous reentrant path completed successfully on both platforms with no observed deadlock, crash, or stack failure during the test run.

**Framework policy constraint (per `docs/RUNTIME_LIFECYCLE.md`):**
Even though immediate reentrant UI mutations are technically possible on the platform thread, production Natively must defer full framework commits (rebuild, layout, diffing) until the native event stack unwinds to avoid uncontrolled nested layout passes and state races.

## Architectural insights for Natively

1. **Hot Reload Integration**:
   Flutter Zero does not include `package:flutter/widgets.dart`, so the default `WidgetsBinding` reassemble handler is absent. When `r` is pressed, the Flutter CLI tool invokes the VM service extension `ext.flutter.reassemble`. Natively's `RuntimeAdapter` must register this extension:
   ```dart
   developer.registerExtension('ext.flutter.reassemble', (method, parameters) async {
     nativelyFramework.reassemble();
     return developer.ServiceExtensionResponse.result('{}');
   });
   ```
   (Recorded reload timings: iOS simulator 73ms, iOS physical device 174ms, Android emulator 310ms are observations from the test run rather than guaranteed framework behaviour).
2. **Hot Restart Integration**:
   Flutter Zero's `dart:ui` includes a dedicated hook:
   ```dart
   PlatformDispatcher.instance.registerHotRestartListener(() {
     nativelyHost.reset();
   });
   ```
   This provides a lifecycle hook that production Natively can use to perform native cleanup before the isolate restarts (validating ADR-0005). In the spike, `natively_spike_reset()` clears callback function pointers and restores visible control state (`"Counter: 0"`). The host `UIViewController` and `MainActivity` instances themselves remain alive. (Recorded restart timings: iOS simulator 95ms, iOS physical device 660ms, Android emulator 117ms are observations from the test run rather than guaranteed framework behaviour).

3. **Threading Model**:
   Both iOS and Android execute Dart exclusively on the platform UI thread in Flutter Zero. This validates ADR-0005 and ADR-0002: native mutations and measurements can be performed with low-overhead synchronous FFI without explicit cross-thread marshaling.

## Problems found

1. **Initial Hot Reload UI update without service extension**:
   Without registering `ext.flutter.reassemble`, the Dart VM reloads the source code, but no callback is invoked to re-evaluate the UI until the next user event occurs. Registering `ext.flutter.reassemble` fully resolved this.
2. **Physical Devices**:
   iOS physical device execution was verified live on an iPhone 14 Pro Max (`Bin Emmanuel’s iPhone (new)`, iOS 26.6.1) over wireless debugging in task-534, proving 32 physical button taps, hot reload (174ms), and hot restart (660ms). No physical Android device was attached (Android verification was conducted on Pixel 9 Pro emulator); Android physical device execution is deferred to a later physical-hardware verification stage.
3. **Startup ordering / native-host readiness**:
   Dart may begin executing before the native host view/controller/activity is ready. The spike native layer currently guards against unavailable host state (via optional chaining in Swift and null checks in JNI), but production Natively must define an explicit host-ready/bootstrap lifecycle.

## Accepted limitations

1. **iOS simulator release-mode limitation**:
   Flutter does not support `--release` mode for iOS simulators (`Release mode is not supported for simulators`). Release AOT was verified via `flutter build ios --release --no-codesign` targeting device architecture, producing `Runner.app (6.1MB)`.
2. **Physical Device Runtime Execution (Android)**:
   Physical device execution for Android was not tested due to local hardware unavailability; Android verification was conducted on the official emulator supplemented by device-target release AOT compilation. iOS physical device execution was verified live.
3. **Startup Readiness Race**:
   Dart may begin executing before the native host is ready; the spike native layer currently guards against unavailable host state with null checks. The production runtime adapter must define an explicit host-ready handshake.

## Decision

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
```

# Flutter Zero Spike Results

**Status:** COMPLETED

**Gate:** PASSED

## Revisions

```text
Flutter Zero remote: https://github.com/knopp/flutter_zero.git
Flutter Zero revision: 851a7be53b09c99a7ca52a5f32e5b627592ba1de
Flutter tooling: 3.48.0-0.4.pre (master)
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
iOS physical device: 00008120-000C4CA61168C01E (Detected wirelessly with code -27; physical cable/dev mode not configured; recorded as unverified on physical hardware)
Android SDK: 36.0.0 (/Users/binemmanuel/Library/Android/sdk)
NDK: 28.2.13676358 / 27.0.12077973
JDK: OpenJDK Runtime Environment 21.0.6+-13391695-b895.109 (/Applications/Android Studio.app/Contents/jbr/Contents/Home)
Android emulator: Pixel_9_Pro (emulator-5554, Android 16 / API 36)
Android physical device: None attached
```

## Results

| Capability | iOS | Android | Notes |
|---|---|---|---|
| Debug build | PASSED | PASSED | iOS: `build/ios/iphonesimulator/Runner.app`; Android: `app-debug.apk` built with CMake `libnatively_spike.so` |
| Release build | PASSED | PASSED | iOS: `build/ios/iphoneos/Runner.app` (6.1MB AOT); Android: `app-release.apk` (16.4MB AOT) |
| Launch | PASSED | PASSED | Launched via `flutter run` on iPhone 17 Pro Max simulator and Pixel 9 Pro emulator |
| Dart -> native FFI | PASSED | PASSED | iOS: `natively_spike_set_text` -> `UILabel.text`; Android: `natively_spike_set_text` -> JNI -> `TextView.setText` |
| Native -> Dart callback | PASSED | PASSED | iOS: `UIButton` tap -> `DartCallback` via `Pointer.fromFunction`; Android: `Button.setOnClickListener` -> JNI -> C++ -> Dart callback |
| UI-thread behaviour | PASSED | PASSED | Dart `main()`, native controls, and event callbacks all run synchronously on the main platform UI thread |
| Hot reload | PASSED | PASSED | Preserves native host and Dart state; triggers UI refresh via `ext.flutter.reassemble` extension (iOS: 73ms, Android: 310ms) |
| Hot restart | PASSED | PASSED | Coordinated native reset via `PlatformDispatcher.instance.registerHotRestartListener`; Dart state reset cleanly (iOS: 95ms, Android: 117ms) |
| Native host reset | PASSED | PASSED | `natively_spike_reset()` clears native callbacks and resets hierarchy to initial state |

## Threading observations

### iOS
- **Dart `main()` thread**: `threadId = 605549`, `isMainThread = true`
- **Native UIKit creation/mutation**: Runs on `Thread.isMainThread = true`
- **Native -> Dart callback**: Enters Dart synchronously on `threadId = 605549`, `isMainThread = true`
- **Dart -> Native FFI call from callback**: Synchronously updates `UILabel` on the exact same thread (`605549`) without thread marshaling or context switching.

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

**Result:** Synchronous reentrancy executed without deadlocks, memory corruption, or stack overflow on both iOS and Android.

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
2. **Hot Restart Integration**:
   Flutter Zero's `dart:ui` includes a dedicated hook:
   ```dart
   PlatformDispatcher.instance.registerHotRestartListener(() {
     nativelyHost.reset();
   });
   ```
   This provides the exact reset lifecycle required by ADR-0005, clearing native object handles and callback registrations before the isolate restarts and runs `main()`.

3. **Threading Model**:
   Both iOS and Android execute Dart exclusively on the platform UI thread in Flutter Zero. This validates ADR-0005 and ADR-0002: native mutations and measurements can be performed with low-overhead synchronous FFI without cross-thread context switches.

## Problems found

1. **Initial Hot Reload UI update without service extension**:
   Without registering `ext.flutter.reassemble`, the Dart VM reloads the source code, but no callback is invoked to re-evaluate the UI until the next user event occurs. Registering `ext.flutter.reassemble` fully resolved this.
2. **Physical Devices**:
   Wireless connection to the developer iPhone reported code -27 (developer mode / USB pairing required). Testing was performed on the official iOS simulator and Android emulator. Physical device testing is deferred to hardware-attached CI/testing stages.

## Accepted limitations

1. **Simulator AOT Release**:
   Flutter does not support `--release` mode for iOS simulators (`Release mode is not supported for simulators`). Release AOT was verified via `flutter build ios --release --no-codesign` targeting device architecture, producing `Runner.app (6.1MB)`.

## Decision

```text
GATE: PASSED
```

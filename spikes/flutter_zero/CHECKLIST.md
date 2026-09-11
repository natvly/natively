# Flutter Zero Spike Checklist

## Environment

- [x] Flutter Zero revision recorded (`851a7be53b09c99a7ca52a5f32e5b627592ba1de`)
- [x] Flutter tooling version and upstream revision recorded (`3.48.0-0.4.pre (master)`, `bea08b59e4d67d3deefe621b669bbcda3b396fe3`)
- [x] Dart SDK version recorded (`3.14.0-95.1.beta`)
- [x] macOS/Xcode version recorded (`macOS 26.6.2 (25G83)`, `Xcode 26.3 Build 17C529`)
- [x] Android SDK/NDK/JDK versions recorded (`Android SDK 36.0.0`, build NDK `28.2.13676358` / installed `27.0.12077973`, `JDK 21.0.6`)
- [x] test devices/simulators recorded (iOS: `4BEEB407-A469-4FAA-B653-C564FC7BBD3B`, Android: `emulator-5554`)

## Dart/runtime

- [x] Dart `main()` executes
- [x] application can schedule framework-like work
- [x] runtime/platform thread behaviour recorded

## iOS

- [x] debug build (simulator: `build/ios/iphonesimulator/Runner.app`)
- [x] release build (device: `build/ios/iphoneos/Runner.app`)
- [x] launch in simulator (`iPhone 17 Pro Max`)
- [x] launch on physical device when available (verified live on iPhone 14 Pro Max / iOS 26.6.1: 32 physical taps, reload 174ms, restart 660ms)
- [x] Dart -> C ABI -> UIKit (`natively_spike_set_text` -> `UILabel.text`)
- [x] native UIButton -> Dart callback (`@convention(c)` pointer via `Pointer.fromFunction`)
- [x] Dart callback can update UILabel (synchronous update from callback handler verified)
- [x] hot reload (verified with `ext.flutter.reassemble` hook, 73ms)
- [x] hot restart (verified with `registerHotRestartListener`, 95ms)
- [x] host reset behaviour proven (native callback registrations and visible control state reset; `natively_spike_reset` clears callbacks and restores visible text while preserving host view/controller instances)

## Android

- [x] debug build (`build/app/outputs/flutter-apk/app-debug.apk`)
- [x] release build (`build/app/outputs/flutter-apk/app-release.apk`)
- [x] launch in emulator (`Pixel_9_Pro` on `emulator-5554`)
- [ ] launch on physical device when available (no physical Android device attached)
- [x] Dart FFI -> C/C++ -> JNI -> Android Views (`natively_spike_set_text` -> JNI -> `TextView.setText`)
- [x] native button -> Dart callback (`Button.setOnClickListener` -> JNI -> C++ function pointer -> Dart callback)
- [x] Dart callback can update TextView (synchronous JNI callback -> TextView update verified)
- [x] hot reload (verified with `ext.flutter.reassemble` hook, 310ms)
- [x] hot restart (verified with `registerHotRestartListener`, 117ms)
- [x] host reset behaviour proven (native callback registrations and visible control state reset; `natively_spike_reset` clears callbacks and restores visible text while preserving host view/controller instances)

## Reentrancy

- [x] nested native -> Dart -> native call experimentally tested (verified synchronously without deadlock)
- [x] result documented
- [x] no production scheduling design inferred from guesswork

## Result

- [x] `RESULTS.md` completed
- [x] blockers documented
- [x] ADR requirement evaluated (no new ADR required; findings remain consistent with ADR-0005)
- [x] gate status explicitly set (`GATE: PASSED WITH ACCEPTED LIMITATIONS`)

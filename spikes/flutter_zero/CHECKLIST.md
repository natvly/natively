# Flutter Zero Spike Checklist

## Environment

- [ ] Flutter Zero revision recorded
- [ ] upstream Flutter tooling revision recorded
- [ ] Dart SDK version recorded
- [ ] macOS/Xcode version recorded
- [ ] Android SDK/NDK/JDK versions recorded
- [ ] test devices/simulators recorded

## Dart/runtime

- [ ] Dart `main()` executes
- [ ] application can schedule framework-like work
- [ ] runtime/platform thread behaviour recorded

## iOS

- [ ] debug build
- [ ] release build
- [ ] launch in simulator
- [ ] launch on physical device when available
- [ ] Dart -> C ABI -> UIKit
- [ ] native UIButton -> Dart callback
- [ ] Dart callback can update UILabel
- [ ] hot reload
- [ ] hot restart
- [ ] host reset behaviour proven

## Android

- [ ] debug build
- [ ] release build
- [ ] launch in emulator
- [ ] launch on physical device when available
- [ ] Dart FFI -> C/C++ -> JNI -> Android Views
- [ ] native button -> Dart callback
- [ ] Dart callback can update TextView
- [ ] hot reload
- [ ] hot restart
- [ ] host reset behaviour proven

## Reentrancy

- [ ] nested native -> Dart -> native call experimentally tested
- [ ] result documented
- [ ] no production scheduling design inferred from guesswork

## Result

- [ ] `RESULTS.md` completed
- [ ] blockers documented
- [ ] required ADR created if assumptions changed
- [ ] gate status explicitly set

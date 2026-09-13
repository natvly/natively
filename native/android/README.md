# Android native host — Phase 5

The canonical Android host creates `NativelyViewGroup`, `TextView`, and `Button` from binary `MutationBatch` records. It applies Dart-computed frames directly through `NativelyViewGroup.LayoutParams`, validates the entire batch before applying it (two-phase commit), and retains `View` instances across compatible property updates. Text measurement (Phase 6) and public Flex layout (Phase 7) are outside this phase.

## Architecture

```text
Dart
  ↓
Natively framework / engine
  ↓
Dart FFI (`NativelyFfiBindings.android`)
  ↓
stable C ABI (`natively_android_*`)
  ↓
Android C/C++ adapter (`natively_android_jni.cpp`)
  ↓
JNI (`NativelyAndroidBridge`)
  ↓
Kotlin host (`NativelyAndroidHost`)
  ↓
Android Views (`NativelyViewGroup`, `TextView`, `Button`)
```

- **Dart-owned geometry**: Structural layout is strictly computed by Dart and converted to device pixels via `NativelyDensity`. Android layout systems (`LinearLayout`, `ConstraintLayout`, Compose) never determine structural positions or sizes.
- **Two-phase commit**: Phase A pre-validates the complete mutation batch against a shadow model. If any opcode, type, or constraint fails, zero changes are made to live views.
- **Object identity preservation**: Live `TextView` and `Button` instances survive compatible property updates without recreation.
- **Explicit startup readiness**: Dart/Natively cannot issue mutations before `rootView` is attached. Off-readiness requests return `HOST_NOT_READY` (-19).
- **Threading enforcement**: View operations and event dispatches execute on the Android UI thread (`Looper.getMainLooper()`). Off-thread mutations are rejected with `THREAD_VIOLATION` (-14).

## Verification layers

- `cd example/counter/android && FLUTTER_STORAGE_BASE_URL=https://engine.flutter0.dev ./gradlew testDebugUnitTest`:
  Runs the complete Kotlin host test suite on Robolectric (23 tests: `NativelyDensityTest`, `NativelyWireDecoderTest`, `NativelyAndroidHostTest`).
- `cd example/counter/android && FLUTTER_STORAGE_BASE_URL=https://engine.flutter0.dev ./gradlew assembleDebug`:
  Compiles `libnatively_android.so` for arm64-v8a, armeabi-v7a, and x86_64 and packages the complete debug APK.
- `dart test test/native_integration/android_counter_vertical_slice_test.dart`:
  Runs the end-to-end framework test asserting that canonical Counter on Android triggers events, updates state, and retains control identity.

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

## Source snapshot integration

`natively create` vendors the SDK and matching Android integration together.
The app module applies the SDK's `native/android/refresh-dependencies.gradle`
alongside its shared Kotlin source set. The script pins AndroidX
SwipeRefreshLayout 1.2.0 for `RefreshIndicator`. A project upgrading a
previous generated snapshot should run `natively create` in a staging
directory with the original application ID, then merge the SDK and platform
integration from that generation. Generated Android JNI entry points include
the app's package name. Preserve the live project's app source and app-owned
Gradle configuration. Add the generated `apply`
line if the project already points at its local `natively_sdk/native/android`.
The native host capability comes from the paired binary and is independent
of Android API level.

## Verification layers

Run both Android suites from the repository root with an emulator running or a device connected:

```bash
./tool/test_android.sh
```

For a fresh run, use `./tool/test_android.sh --rerun-tasks`. The script sets the Flutter Zero artifact host unless already configured, checks device availability, and passes additional arguments to Gradle. It uses the existing local Android/Flutter Zero SDK configuration.

- `cd examples/counter/android && FLUTTER_STORAGE_BASE_URL=https://engine.flutter0.dev ./gradlew testDebugUnitTest`:
  Runs the complete Kotlin host test suite on Robolectric (28 tests: `NativelyDensityTest`, `NativelyWireDecoderTest`, `NativelyAndroidHostTest`).
- `cd examples/counter/android && FLUTTER_STORAGE_BASE_URL=https://engine.flutter0.dev ./gradlew assembleDebug`:
  Compiles `libnatively_android.so` for arm64-v8a, armeabi-v7a, and x86_64 and packages the complete debug APK.
- `dart test test/native_integration/android_counter_vertical_slice_test.dart`:
  Runs the platform-neutral framework fixture with an in-memory mutation consumer; this does not exercise Android or JNI.

- `cd examples/counter/android && FLUTTER_STORAGE_BASE_URL=https://engine.flutter0.dev ./gradlew connectedDebugAndroidTest`:
  Runs `CounterAcceptanceTest` on a connected Android emulator/device. It launches the real Counter Activity and Dart entrypoint, clicks the native Button twice, waits for Dart-driven text updates, verifies deferred native updates, and checks retained root/TextView/Button identity and density-scaled fixture geometry. No host callback or JNI endpoint is replaced. Platform CI runs this on an API 34 x86_64 emulator and uploads reports and logcat on completion or failure.

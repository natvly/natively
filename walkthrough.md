# Walkthrough: Phase 4 — Surgical Correction & Canonical Counter Verification

This walkthrough documents the complete surgical Phase 4 correction for **Natively Phase 4: iOS Vertical Slice**.

---

## 1. Summary of Accomplishments

1. **Restored Phase -1 Feasibility Spike**:
   - `spikes/flutter_zero/spike_app` restored to commit `36ff209` (`git diff 36ff209 -- spikes/flutter_zero/spike_app` is empty).
   - Removed canonical Phase 4 Counter application code and runtime files from `spike_app`.
   - Verified that `spike_app` builds cleanly and independently with the pinned Flutter Zero toolchain (`flutter build ios --simulator --debug`).

2. **Created Canonical Phase 4 Counter App under `example/counter`**:
   - Established self-contained standalone structure: `example/counter/` with its own `pubspec.yaml`, `lib/counter.dart`, `lib/main.dart`, `lib/flutter_zero_runtime.dart`, and iOS project (`ios/Runner`, `ios/RunnerTests`).
   - Counter `StatefulWidget` (`Counter`, `CounterState`) lives in `example/counter/lib/counter.dart` and is not exposed via `natively_widgets` public API barrel.
   - `example/counter` does not import or depend on `spikes/flutter_zero/spike_app`.

3. **Moved Real iOS UIKit Acceptance to `example/counter/ios/RunnerTests`**:
   - Ported acceptance tests to [RunnerTests.swift](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/example/counter/ios/RunnerTests/RunnerTests.swift).
   - Verified on iOS Simulator (`iPhone 17`) via `xcodebuild test`:
     - Initial render: `UILabel` ("Count: 0"), `UIButton` ("Increment"), `UIView` content root (200x120 Dart layout).
     - Explicit `mountContentRoot(0)` attaches content to platform root container.
     - Real UIKit action: `UIButton.sendActions(for: .touchUpInside)`.
     - Event ingress: native callback -> `FfiEventBridge` -> `NativelyEngine.dispatchEvent` -> `Button.onPressed` -> `setState()`.
     - Deferred/coalesced flush: no reentrant commit during event ingress.
     - Incremental update: exactly one mutation `SetProperty(1, "text", "Count: 1")` committed via FFI.
     - Object identity preserved: `initialLabel === finalLabel`, `initialButton === finalButton`.

4. **Event Lifecycle & Canonical Ordering Invariants**:
   - Updated `NativelyIosHost.swift` Phase A validation to track shadow event registrations.
   - Rejects `DELETE_NODE` if node has active event registrations (`activeEventRegistrations = -18`).
   - Verified `UNREGISTER_EVENT` before `DELETE_NODE` succeeds.
   - Verified failed deletion leaves registry and event state unchanged.
   - Avoided mutating `registeredEvents` while iterating by taking snapshot copies during reset.

5. **Fixed-Width C ABI**:
   - C interface: `uint64_t` for mutation buffer length, event payload length, and view count.
   - Dart FFI bindings: `Uint64` / `int`.
   - Swift C exports: `UInt64`, safely checked against `UInt64(Int.max)` before constructing buffer pointers.
   - Updated [natively_ios.h](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/native/ios/include/natively_ios.h), [bindings.dart](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_ffi/lib/src/transport/bindings.dart), [NativelyIosHost.swift](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/native/ios/Sources/NativelyIos/NativelyIosHost.swift), and [FFI_ABI.md](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/FFI_ABI.md).

6. **Parser & Geometry Alignment**:
   - Dart `BinaryMutationBatchDecoder` strictly rejects non-canonical boolean bytes (anything other than 0 or 1), non-finite floating values (`NaN`, `Inf`), and negative rect/size dimensions.
   - Swift `NativelyWireDecoder` strictly rejects non-canonical booleans and non-finite / negative dimensions.
   - Verified parity with unit tests in both Dart (`wire_encoder_decoder_test.dart`) and Swift (`NativelyIosTests.swift`).

7. **Documentation & Hygiene**:
   - Restored and expanded architecture, lifetime, and threading doc-comments across C, Dart, and Swift headers.
   - Restored readable multi-line code style in `NativelyWire.swift` and `NativelyIosHost.swift`.
   - Updated documentation naming the spike (`SUPPORTED_SURFACE.md`, `RUNTIME_LIFECYCLE.md`, `PERFORMANCE_ARCHITECTURE.md`, `native/ios/README.md`, `test/native_integration/README.md`) to point to `example/counter`.
   - Preserved repository compatibility baseline: Flutter 3.47.2 / Dart 3.13.2.

---

## 2. Verification Results

| Suite / Test | Command | Result |
|---|---|---|
| **Full Repo Verification** | `./tool/verify.sh` | **ALL PASSED (27.14s)** |
| **Dart Code Formatting** | `dart run tool/format.dart --output=none --set-exit-if-changed` | **PASSED (0 changed)** |
| **Dart Static Analysis** | `dart analyze --fatal-infos` | **PASSED (0 issues)** |
| **Repo Hygiene Validator** | `dart run tool/verify_hygiene.dart` | **PASSED (0 violations)** |
| **Git Diff Whitespace Check**| `git diff --check` | **PASSED** |
| **Swift Host Package Tests** | `swift test --package-path native/ios` | **14/14 PASSED (0.006s)** |
| **iOS Simulator Acceptance** | `xcodebuild test -workspace example/counter/ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=iPhone 17'` | **TEST SUCCEEDED (2.116s)** |
| **Phase -1 Spike Build** | `flutter build ios --simulator --debug` (in `spikes/flutter_zero/spike_app`) | **SUCCEEDED (16.3s)** |

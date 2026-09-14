# Task Specification: Pre-Phase-6 Cross-platform Bootstrap & Distribution Gate

## Title

Cross-platform Application Bootstrap (`runApp`) & Toolchain Distribution (`natively_cli`)

## Goal

Establish `package:natively` with canonical entry point `runApp(const MyApp())` for iOS and Android, eliminating manual application-level FFI wiring, runtime session setup, and native root mounting. Provide deterministic Flutter Zero runtime provisioning, local caching (`~/.natively/runtimes/`), and canonical CLI workflows (`natively create`, `run`, `build`) without user-managed `FLUTTER_ROOT`. Migrate the canonical Counter example and prove native acceptance on iOS and Android.

## Owning module

- Application Bootstrap & Composition Root: `natively` (`packages/natively`)
- Runtime Lifecycle Integration: `natively_runtime` (`packages/natively_runtime`)
- Toolchain Provisioning & CLI: `natively_cli` (`packages/natively_cli`)

## Required reading

- `AGENTS.md`
- `README.md`
- `ARCHITECTURE.md`
- `QUALITY_BAR.md`
- `docs/MODULE_BOUNDARIES.md`
- `docs/NODE_MODEL.md`
- `docs/RECONCILIATION.md`
- `docs/LAYOUT.md`
- `docs/FFI_ABI.md`
- `docs/NATIVE_HOSTS.md`
- `docs/RUNTIME_LIFECYCLE.md`
- `docs/API_FIDELITY.md`
- `docs/TESTING.md`
- `docs/ROADMAP.md` (Pre-Phase-6 gate)
- `docs/adr/0005-runtime-isolation.md`

## Existing abstractions to inspect

- `RuntimeAdapter` (`packages/natively_runtime/lib/src/runtime_adapter.dart`)
- `RuntimeSession` (`packages/natively_runtime/lib/src/runtime_adapter.dart`)
- `NativelyEngine` (`packages/natively_engine/lib/src/engine.dart`)
- `NativeControlRoot` & `NativeControlRootElement` (`packages/natively_widgets/lib/src/native_control.dart`)
- `NativelyFfiBindings` (`packages/natively_ffi/lib/src/transport/bindings.dart`)
- `FfiEventBridge` (`packages/natively_ffi/lib/src/transport/ffi_event_bridge.dart`)
- `FfiMutationConsumer` (`packages/natively_ffi/lib/src/transport/ffi_consumer.dart`)
- `FlutterZeroRuntime` (`example/counter/lib/flutter_zero_runtime.dart`)
- `example/counter/lib/main.dart`
- `example/counter/ios/RunnerTests/RunnerTests.swift`
- `example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt`
- `packages/natively_cli/`
- `spikes/flutter_zero/RESULTS.md`
- `docs/TOOLCHAIN.md`
- `tool/verify.dart`

## Semantic requirements

1. **Canonical Public Bootstrap**:
   - Expose `void runApp(Widget app)` in `package:natively/natively.dart`.
   - `runApp()` owns complete composition: platform discovery, FFI bindings, event bridge, layout owner, dirty queue, engine, root element, materializer, runtime session, initial build, layout, initial mutation commit, and content root mounting.
   - Application code contains zero manual FFI, zero dynamic library lookups, zero `RuntimeSession`, and zero `NativeControlRoot`.
   - Repeated calls to `runApp()` perform a deterministic root element update rather than duplicating sessions or bridges.
   - Hot restart disposes the session, unregisters callbacks, resets engine, and resets the host, allowing subsequent `runApp()` to cleanly bootstrap.
   - Hot reload (`ext.flutter.reassemble`) triggers framework reassembly, rebuilding affected elements and committing resulting mutations while preserving state and native identity.

2. **Runtime Manifest & Pinning**:
   - Define authoritative runtime manifest specifying exact Flutter Zero commit (`851a7be53b09c99a7ca52a5f32e5b627592ba1de`), engine revision (`4d75e2f08def56953383c330651a2101544b8836`), Dart SDK (`3.14.0-95.1.beta`), repository URL, storage base URL, and schema version.
   - Prohibit silent fallback to arbitrary globally installed Flutter SDKs.

3. **Runtime Cache & Provisioning**:
   - Manage local cache under `~/.natively/runtimes/<runtime-id>/` (configurable via environment for testing).
   - Atomic installation with temporary directory staging and verification before activating cache.
   - Reuse verified cache on warm runs.
   - Detect corrupt or incomplete caches and safely recover.
   - Support paths containing spaces.

4. **Canonical CLI Workflow**:
   - `natively create <app_name>`: scaffolds a supported Natively application using `runApp(const MyApp())` with iOS and Android platform hosts, no hard-coded developer paths, no checked-in SDK, usable outside the monorepo and in paths with spaces.
   - `natively run`: provisions pinned runtime if needed, verifies integrity, prepares platform config, and launches application on target device/simulator.
   - `natively build`: provisions pinned runtime if needed, builds platform artefacts (APK, iOS app) without bundling the full developer Flutter Zero SDK.

5. **Counter Migration**:
   - Migrate `example/counter/lib/main.dart` to `runApp(const CounterApp())`.
   - Ensure iOS `RunnerTests.swift` and Android `CounterAcceptanceTest.kt` continue passing without semantic degradation.

## Invariants affected

- `BOOTSTRAP-001`: Application entry point is platform-neutral `runApp(Widget app)`.
- `BOOTSTRAP-002`: Exactly one composition root wires framework, engine, runtime, and FFI packages.
- `LIFECYCLE-001`: Native mutations are deferred until native event dispatch unwinds.
- `LIFECYCLE-002`: Repeated `runApp()` updates root element compatibly without leaking resources.
- `LIFECYCLE-003`: Hot restart resets all Dart state and native host state.
- `LIFECYCLE-004`: Hot reload preserves compatible State and native view identity.
- `TOOLCHAIN-001`: Runtime version is strictly pinned and managed by Natively; `FLUTTER_ROOT` is not required.
- `TOOLCHAIN-002`: Generated projects contain no hard-coded developer paths and work outside monorepo.

## Non-goals

- Phase 6 native text measurement.
- Public Row, Column, Flex, Expanded, Flexible, Stack.
- Scrolling, text input, navigation, or plugin SDK expansion.
- Writing a custom Dart compiler or replacing Flutter Zero's build system.

## Public API changes

New public package `package:natively`:
- `void runApp(Widget app)`
- Re-exports of `natively_foundation`, `natively_geometry`, `natively_framework`, `natively_widgets`.

New CLI package `natively_cli`:
- Commands: `create`, `run`, `build`.

## Architecture changes

- Introduction of `packages/natively` as the canonical application package and composition root. Requires ADR-0008.
- Introduction of authoritative runtime manifest and managed toolchain cache architecture. Requires ADR-0009.

## Edge cases

- `runApp()` invoked multiple times in the same session.
- `runApp()` invoked on an unsupported platform (fails with actionable error).
- Host not ready at startup (`isHostReady == 0`).
- Cold runtime cache provisioning interrupted mid-download.
- Corrupt cache with missing files or mismatched commit hash.
- Generated project located in a directory path containing spaces.
- Generated project located outside the Natively monorepo.
- Concurrent provisioning processes targeting the same cache directory.

## Required tests

### Unit & Integration
- `packages/natively/test/bootstrap_test.dart`:
  - `runApp()` lifecycle, initial commit, content mounting.
  - Repeated `runApp()` updates root element and triggers deferred flush.
  - Hot restart resets engine, closes events, disposes elements, resets host.
  - Hot reload marks elements dirty and triggers deferred flush.
  - Error when running on unsupported platform.
  - Error when ABI version mismatches or host is not ready.
- `packages/natively_cli/test/manifest_test.dart`:
  - Manifest parsing, validation, serialization, pinned values.
- `packages/natively_cli/test/provisioner_test.dart`:
  - Cold cache provisioning into temporary directory.
  - Warm cache reuse without redownload.
  - Corrupt cache detection and automatic recovery.
  - Cache operations in paths containing spaces.
- `packages/natively_cli/test/create_command_test.dart`:
  - Project scaffolding outside monorepo.
  - Project scaffolding in paths containing spaces.
  - Generated project structure, pubspec, entrypoint, platform files.
  - Generated project dependency resolution and build preparation.

### Native acceptance
- iOS: `example/counter` running on iOS Simulator with `RunnerTests.swift` passing.
- Android: `example/counter` running on Android with `CounterAcceptanceTest.kt` passing.

## Expected files to change

- [NEW] `docs/adr/0008-canonical-application-package-and-composition-root.md`
- [NEW] `docs/adr/0009-pinned-runtime-provisioning-and-cache-architecture.md`
- [NEW] `packages/natively/` (complete package: `pubspec.yaml`, `lib/natively.dart`, `lib/src/bootstrap.dart`, `test/`)
- [MODIFY] `packages/natively_cli/` (`pubspec.yaml`, manifest, cache, commands: `create`, `run`, `build`, tests)
- [MODIFY] `example/counter/lib/main.dart` (migrate to `runApp(const CounterApp())`)
- [MODIFY] `example/counter/pubspec.yaml`
- [MODIFY] `ARCHITECTURE.md`
- [MODIFY] `docs/MODULE_BOUNDARIES.md`
- [MODIFY] `docs/SUPPORTED_SURFACE.md`
- [MODIFY] `docs/ROADMAP.md`
- [MODIFY] `pubspec.yaml` (workspace entry)
- [MODIFY] `tool/verify_architecture.dart`
- [MODIFY] `tool/verify_hygiene.dart`
- [MODIFY] `.github/workflows/platform-ci.yaml`

## Definition of done

1. `runApp(const MyApp())` is the canonical entry point on iOS and Android.
2. Application code performs zero manual FFI, zero `RuntimeSession` or `NativeControlRoot` creation.
3. Natively manages pinned Flutter Zero toolchain without user-configured `FLUTTER_ROOT`.
4. Cold-cache provisioning, warm cache reuse, and corrupt cache recovery pass automated tests.
5. `natively create`, `run`, and `build` work on paths with spaces and outside monorepo.
6. Canonical Counter example migrated and passes real iOS and Android native acceptance tests.
7. Full `./tool/verify.sh` pipeline passes cleanly.

# Pre-Phase-6 repair: evidence and remaining limits

Report date: 2026-09-14. **Gate status: NOT COMPLETE.** Local repository and
platform acceptance passed. The edited GitHub Actions workflow has not been
executed remotely; that criterion is **NOT VERIFIED**. No public feature is
promoted to supported.

## 1. Independently confirmed issues and root causes

| Issue | Source-level cause | Repair |
|---|---|---|
| Half-active bootstrap | `_activeSession` was assigned before runtime start, first commit and root mounting | Publish only after all startup operations succeed; roll back private state on failure |
| Off-thread native side effects | Thread probe was read but not enforced until after reset/layout/bridge work | Validate both native and adapter thread contracts before reset |
| Silent hot-restart loss | Registration result was ignored; stub had a different return contract | Required capability returns a boolean and absence fails loudly; exact listener is removed on cleanup |
| Suppressed reassemble failures | Broad catch hid arbitrary service-extension failures | Register extension once, use a replaceable callback, clear it on teardown; unexpected errors propagate |
| Destructive runtime repair | Existing directory was deleted before clone/checkout/verification | Independent verified generation and one-link activation; old generation retained |
| False runtime verification | Launcher existence and self-reported metadata could pass without Git/Dart/engine | Actual HEAD/clean tracked files, complete manifest metadata, engine identity/stamps, embedded Dart executable/version and required artifacts checked |
| Incomplete cold provisioning | Checkout was declared ready before runtime caches were populated | Run pinned runtime `precache --android` and, on macOS, `--ios`, then verify before activation |
| Placeholder generated projects | Empty Activity/AppDelegate and incomplete Gradle/Xcode files | Reuse canonical Counter platform infrastructure plus canonical native source snapshot |
| Unresolvable generated dependencies | Hosted `natively: ^0.1.0` pointed at unpublished workspace packages | Copy the whole transitive Natively source set; use project-local relative overrides |
| CI bypassed distribution | CI manually cloned/configured Flutter Zero and tested only the example | Both platform jobs invoke the cold managed-runtime/generated-project script |
| CLI toolchain drift | Utilities executed arbitrary `dart` on PATH | Use and validate the running development SDK or explicit `NATIVELY_DART` |
| Misleading native test flag | `--native` ran Dart tests and printed instructions | Reject it with exit 64 and identify the actual native workflows |
| Spike-only production handshake | iOS looked up `natively_spike_is_main_thread` | Stable symmetric iOS host probe, header/binding/docs/tests updated |
| Incorrect cache environment semantics | `NATIVELY_HOME` was ignored | Explicit/cache-directory/Natively-home/user-home precedence tested |
| Misleading prune output | Forced removal described all deletions as inactive; retained runtime called ready without verifying it | Accurate noninteractive force wording, active protection, staging exclusion and generation cleanup |
| Doctor overclaimed prerequisites | Missing Android/JDK components could be warnings; several checks were absent | Check the documented concrete prerequisites and block missing mandatory Android components |

No `RuntimeManager` implementation exists in this tree; provisioning ownership
is `RuntimeCache` and was kept there.

## 2. Additional problems found

- An Element whose first build threw could escape parent ownership before
  cleanup, leaving its State undisposed. A red regression observed dispose count
  zero; `inflateWidget` now tears down the privately owned failed child.
- Failed scheduling left `_pending` set. It now clears before rethrowing.
- A teardown exception skipped all remaining cleanup. Runtime teardown now
  attempts every resource and reports accumulated failures.
- Event bridge construction could leak its callable after registration failed.
  It now unregisters before releasing the callable and rethrows the failure.
- The documented iOS readiness symbol had no implementation. It is now supplied
  by the canonical iOS host.
- Run/build overwrote platform-generated configuration with incomplete content.
  Platform tooling now generates its own configuration.
- Manifest schema defaulting could turn a missing schema into an accepted one;
  version/revision path components also lacked shape validation.
- The iOS SceneDelegate still referenced the renamed controller; the first
  generated iOS build exposed this and it was corrected in the source template.
- The existing low-level iOS FFI integration test opened a relative dylib path,
  rejected by the hardened canonical Dart executable. It now uses a resolved
  absolute file path without weakening the test.
- A retained backup after legacy-cache migration could block later active-cache
  corruption recovery. Recovery now allows verified replacement of the active
  generation while preserving that backup; a regression covers this sequence.
- Several commands ignored unknown arguments, global version aliases were
  unimplemented, and runtime subcommand help displayed the parent help. These
  command contracts were corrected.

## 3. Ownership and inspected abstractions

Existing abstractions inspected:
- `NativelySession`, `DefaultRuntimeAdapter`, `RuntimeSession`, `RuntimeAdapter`.
- `Element.inflateWidget`, existing subtree deactivation/unmount helpers.
- `NativelyEngine`, `NativeControlRootElement`, `LayoutOwner` and materializer.
- `NativelyFfiBindings`, `FfiEventBridge`, `FfiMutationConsumer`.
- `RuntimeCache`, `RuntimeManifest`, command runner and every command.
- Canonical iOS host, Android bridge/host/JNI/CMake and Counter platform projects.

Reason a new abstraction is necessary:
- No new production class/package was needed. Existing owners were extended.
- Synthetic test fixtures and a failure-injection cache subclass isolate
  filesystem transactions; they are not runtime or native-acceptance evidence.

Bootstrap belongs to `natively`; lifecycle scheduling to `natively_runtime`;
failed child ownership to `natively_framework`; bindings/callback allocation to
`natively_ffi`; native capability implementation to `native/ios`; distribution,
provisioning and commands to `natively_cli`.

## 4. Files changed by this repair

- `packages/natively/lib/src/{bootstrap,hot_restart_real,hot_restart_stub}.dart`
  and `packages/natively/test/bootstrap_test.dart`.
- `packages/natively_runtime/lib/src/runtime_adapter.dart` and its session tests.
- `packages/natively_framework/lib/src/element.dart`.
- `packages/natively_ffi/lib/src/transport/{bindings,ffi_event_bridge}.dart`.
- `packages/natively_cli/lib/src/cache/runtime_cache.dart`, runtime manifest,
  command runner, and command implementations for create/run/build/doctor/
  devices/test/format/analyze/pub/clean/runtime/version.
- CLI tests: create, doctor, runtime commands, cache; new runtime transaction,
  development toolchain contract and synthetic fixture support.
- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`, public C header and
  native host tests.
- Counter iOS AppDelegate/SceneDelegate; Android Activity/Application and CMake
  application integration.
- `test/native_integration/ios_vertical_slice_integration_test.dart`.
- `.github/workflows/platform-ci.yaml` and `tool/accept_generated.sh`.
- CLI/toolchain/runtime/ABI docs, ADR index/0009/0010/0011, CLI task contract,
  roadmap, supported surface and this report.

The pre-existing dirty/untracked Pre-Phase-6 implementation was preserved as the
review baseline. This report does not attribute all current Git changes to the
repair. No commit, reset, rebase or publication was performed.

## 5. Architecture decisions and ADRs

The maintainer explicitly approved ADR-0010 and ADR-0011 in this task.

- ADR-0010: local pre-release source snapshots, canonical platform project reuse,
  and the stable iOS bootstrap handshake. Mutation wire ABI remains v1.
- ADR-0011: verified generation directories and atomic active-link replacement.
  Legacy directory migration has an explicit rollback/crash limitation.
- ADR-0009 now references these clarifications. Existing composition/package
  boundaries from ADR-0008 were retained.

No rendering, structural layout, reconciliation identity or threading model was
replaced. No third-party production dependency was introduced.

## 6. Bootstrap rollback design

Validate platform, ABI, native/adapter thread contracts and readiness before
resetting the host. Build the private root/engine/layout state, register the event
bridge, install lifecycle hooks, schedule initial work, flush and mount content.
Publish `_activeSession` only after those operations and initial metrics complete.

On failure, unregister and release callbacks, deactivate/unmount owned Elements,
clear pending engine/runtime work and reset the host. Failed child inflation is
cleaned up before parent ownership is published. Closed lifecycle callbacks
cannot restart work. Reentrant bootstrap is rejected. Repeated successful
`runApp` keeps the existing session and updates its root compatibly.

## 7. Provisioning, verification and repair

The actual Flutter Zero Git HEAD is pinned to
`851a7be53b09c99a7ca52a5f32e5b627592ba1de`. The engine artifact content identity is
`4d75e2f08def56953383c330651a2101544b8836`; this is the pinned engine content hash,
not the engine source Git revision. Embedded Dart is `3.14.0-95.1.beta`.

Provisioning checks out that revision, explicitly pins the engine storage origin
and engine artifact identity, runs precache, writes complete manifest metadata,
and validates the resulting installation before activation. Missing `.git`,
wrong revision, tracked changes, corrupt metadata, wrong engine identity/stamps,
wrong Dart version and missing required artifact files fail verification.

These are **identity and completeness checks, not cryptographic verification of
all binary contents**. No signature/checksum guarantee is claimed. Platform SDKs,
Gradle dependencies and application pub dependencies remain separate build inputs.

A new verified generation is activated by renaming a temporary relative link over
the active link. Failed activation retains the old link/generation. Commands use
resolved generation paths. Old generations remain until explicit prune. In-process
queuing and a filesystem lock serialize provisioning. Prune takes the same lock,
protects the selected generation by default and does not follow external links
for recursive deletion.

Legacy real-directory migration first preserves the old directory in a backup.
Ordinary activation failures restore it; interrupted migration is recoverable on
next invocation. **That one-time legacy migration is not crash-atomic.**

## 8. Generated dependency and host distribution

The generated app contains a `natively_sdk/` snapshot of every required Natively
package and canonical native host sources. Copied manifests leave workspace
resolution, and root dependency overrides point only within the generated project.
The generator reuses canonical Gradle wrapper, JNI/CMake integration, Activity/
Application, Xcode workspace/project, AppDelegate/SceneDelegate and native tests.
Generated identifiers and native source references are adjusted locally.

No hosted Natively release is invented. No dependency points back to the original
checkout. The CLI itself remains a local source-distribution tool; public package
publication/licensing is out of scope. The generated Counter retains the admitted
test-only two-slot fixture rather than introducing an untested public container.

## 9. CLI and spike-contract changes

Development commands use the running stable Dart SDK or `NATIVELY_DART`, validated
against the provisional range; canonical verification still uses 3.13.2. Run/build
use the verified embedded runtime. `test --native` is unsupported and returns 64.
Doctor checks actual documented prerequisites, and does not substitute for builds.
Cache variables have tested precedence. Force prune is explicit/noninteractive.

Production bootstrap uses `natively_ios_is_main_thread`, not the spike probe.
The duplicate Android `natively_spike` library build and fallback load were removed.
Engine names are stable. Phase report symbols remain optional test instrumentation
for the canonical acceptance assertions. The original example's Android package
path and Android legacy compatibility export retain historical names; generated
application identifiers are rewritten and do not depend on that namespace.
The disposable Phase -1 source tree is not used by generation or provisioning.

## 10. Regression and acceptance tests

Added/exercised regression cases include:

- Failure before runtime start (initial build/State disposal), during callback
  registration, lifecycle installation, initial scheduling, commit and root mount.
- Second `runApp` after failure, no published failed session, no live dispatcher,
  queued/lifecycle callbacks after closure, and native/adapter off-thread rejection.
- Missing hot-restart capability and teardown continuing after a cleanup error.
- Cold/warm generation selection, concurrent requests, retained old generation,
  safe prune and activation failure with the old runtime still verified.
- Clone, checkout, provisioning, metadata-write and completeness failures.
- Wrong actual revision, missing Git metadata, engine/Dart/artifact corruption,
  metadata-only false-positive rejection and cache environment precedence.
- Generated file structure/relative dependencies with spaces, native flag rejection,
  incompatible development SDKs and canonical SDK resolution.
- Stable iOS ABI thread/readiness probes, including a background-thread check.

Synthetic runtime fixtures test state transitions only. Real cold provisioning,
external dependency resolution, builds and device tests were executed separately.

## 11. Exact verification commands and evidence locations

Canonical SDK was downloaded to `/private/tmp/natively-repair-evidence/dart-sdk`
from the exact official Dart 3.13.2 macOS ARM64 archive. Initial smoke tests used
the installed 3.12.2 SDK; they are not the canonical gate result.

The following commands were executed (working directory noted):

```sh
# Repository root; canonical full verification
/private/tmp/natively-repair-evidence/dart-sdk/bin/dart --version
env PATH="/private/tmp/natively-repair-evidence/dart-sdk/bin:$PATH" ./tool/verify.sh
git --no-pager diff --check

# native/ios
swift test

# Repository root: exact new distribution acceptance script
# The script creates its own cold NATIVELY_HOME, unsets FLUTTER_ROOT and
# local-source overrides, creates an app with spaces, resolves and builds it.
env PATH="/private/tmp/natively-repair-evidence/dart-sdk/bin:$PATH" ./tool/accept_generated.sh android
```

Final generated application:

```text
/var/folders/x4/4pgtj8zd6_595_nccwcd4h_00000gn/T/natively-distribution.CHiVLp/Natively Acceptance App
```

Final isolated runtime home:

```text
/var/folders/x4/4pgtj8zd6_595_nccwcd4h_00000gn/T/natively-distribution.CHiVLp/runtime home
```

From that generated application, these CLI commands used the canonical executable
and absolute CLI entrypoint. Each run/build/doctor invocation explicitly unset
`FLUTTER_ROOT` and selected the isolated `NATIVELY_HOME` above:

```sh
/private/tmp/natively-repair-evidence/dart-sdk/bin/dart run "/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli/bin/natively.dart" run -d emulator-5554 --no-resident
/private/tmp/natively-repair-evidence/dart-sdk/bin/dart run "/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli/bin/natively.dart" build ios --debug --simulator
/private/tmp/natively-repair-evidence/dart-sdk/bin/dart run "/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli/bin/natively.dart" build apk
/private/tmp/natively-repair-evidence/dart-sdk/bin/dart run "/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli/bin/natively.dart" doctor

# Generated android/ directory
./gradlew connectedDebugAndroidTest --no-daemon

# Generated application root
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=84FF9AB6-3787-4641-848F-36BE25F25433' \
  -resultBundlePath /private/tmp/natively-repair-evidence/final-ios-acceptance.xcresult
```

Full logs are retained locally under `/private/tmp/natively-repair-evidence/`:

| Evidence | Result |
|---|---|
| `repository-verify.log` | Final full canonical verification passed in 57.94 seconds, including all package suites |
| `swift-tests.log` | 15 Swift host tests, zero failures |
| `final-distribution.log` | Cold generation provisioning and verification, create, pub get, debug APK, Gradle host unit tests and instrumentation APK assembly |
| `final-run.log` | Managed-runtime launch/install on emulator-5554; CLI exited successfully |
| `release-apk.log` | Default release APK build passed; reported 16.9 MB |
| `final-ios-build.log` | Generated iOS simulator app build passed |
| `final-android-instrumentation.log` | `connectedDebugAndroidTest` passed; XML reports 1 test, 0 failures/errors/skips |
| `final-ios-xctest.log` | `TEST SUCCEEDED`; UIKit round-trip/identity test passed |
| `final-ios-acceptance.xcresult` | Actual final simulator XCTest result bundle |
| `doctor.log` | Actual development SDK, managed runtime, Xcode and Android prerequisite checks passed |

The first generated iOS attempt exposed the stale SceneDelegate name and failed;
it was fixed, rebuilt and retested. The first canonical root verification exposed
the relative dylib-path issue and failed; it was fixed without skipping the test.
Analyzer findings introduced during editing were corrected before the final gate.
Earlier mocked success claims are not used as evidence.

## 12. CI changes and verification boundary

The iOS and Android platform jobs now install the exact development Dart SDK,
resolve the CLI and invoke `tool/accept_generated.sh`. They no longer manually
clone Flutter Zero or export an application-facing `FLUTTER_ROOT`. Real XCTest
and connected Android instrumentation target the generated app. The existing
repository `ci.yaml` verification remains in place. Android results are uploaded
from the generated project's output directory.

The exact new distribution script was executed successfully locally on macOS.
Remote GitHub Actions execution and the Linux cold-provisioning path are
**NOT VERIFIED**. No workflow was pushed or dispatched in this task.

## 13. Remaining unsupported or limited behavior

- General viewport/environment sizing: bootstrap retains the admitted fixed
  200 × 120 Counter slice. This is not full application-layout support.
- Public Row/Column/Flex/Stack, intrinsic text measurement, scrolling, navigation
  and text input remain outside this repair.
- Generated Counter uses the explicitly test-only Phase 4 two-slot fixture.
- Public package publication, final licensing, independently shipped CLI bundles,
  iOS device release signing and store distribution are not established.
- Interactive hot reload/restart through a live debugger was not separately
  exercised in this repair. Lifecycle behavior has regression tests, and actual
  startup exercised the required platform registration. Interactive validation is
  **NOT VERIFIED**.
- Legacy cache migration is rollback-safe but not crash-atomic. Atomic activation
  applies to the generation representation. Filesystem/power-loss durability and
  process-kill fault injection are **NOT VERIFIED**.
- Runtime checks do not authenticate every binary cryptographically.
- Prune is explicit maintenance; it can remove superseded generations still used
  by an older build. Do not prune concurrently with builds using those generations.
- Optional phase metrics remain acceptance instrumentation, not a rendering ABI.

Flutter API verified: no new Flutter-compatible API was added or claimed.
Flutter baseline retained: Flutter 3.47.2 / Dart 3.13.2.
Intentional deviations: existing experimental native controls, fixed Counter
viewport/test fixture, and Natively-specific Button remain unchanged.

## 14. Explicit completion-criterion ledger

“PASS” below means the described local scope is supported by executed tests and
source inspection; it does not override the remaining limits above.

| Requested criterion | Status/evidence |
|---|---|
| Canonical `runApp` bootstrap works | PASS — both generated native acceptance tests |
| Failed bootstrap rolls back cleanly | PASS — initial-build/bridge/start/schedule/commit/mount regressions |
| No half-active RuntimeSession survives failure | PASS — null active session and successful second bootstrap assertions |
| Thread invariant enforced before side effects | PASS — native and adapter off-thread regressions |
| Generated dependencies resolve outside monorepo | PASS — actual pub get; all Natively dependencies project-local |
| Generated Android app genuinely builds | PASS — debug and default release APK builds |
| Generated iOS app genuinely builds | PASS — simulator build; signed device release NOT VERIFIED |
| Correct native host integration in generated app | PASS — JNI/C ABI/Dart and UIKit round trips |
| `create` works outside repository | PASS — actual generated directory containing spaces |
| `run` uses managed runtime | PASS — actual emulator launch via resolved generation executable |
| `build` uses managed runtime | PASS — Android/iOS builds and runtime logs |
| No manual `FLUTTER_ROOT` required | PASS — unset during managed workflow |
| No manually installed Flutter Zero required | PASS — clean independent clone/provisioning from CLI |
| Cold provisioning works | PASS — final new generation cache |
| Runtime completeness verified | PASS — required artifact checks and damage regressions; not cryptographic authentication |
| Runtime revision verified | PASS — real HEAD/engine identity/embedded Dart checks |
| Failed repair retains valid runtime | PASS — all failure stages, including final link rename |
| Cache recovery works | PASS — corrupt active metadata replaced through verified generation |
| CLI documentation matches actual behavior | PASS within documented experimental surface; unsupported paths explicit |
| Hot-restart integration cannot silently disappear | PASS — required registration and missing-capability regression |
| Expected errors handled narrowly | PASS — expected discovery/verification errors typed; rollback catches rethrow or report failures |
| Production bootstrap avoids disposable spike contracts | PASS — stable host probes, canonical hosts; optional test instrumentation retained |
| CI exercises managed runtime workflow | Configured and identical script passed locally; remote execution **NOT VERIFIED** |
| Real Android instrumentation passes | PASS — 1 test, zero failures/errors/skips |
| Real iOS native acceptance passes | PASS — UIKit Counter round-trip XCTest |
| Phase 0–5 quality gates remain green | PASS — canonical full verification, Swift host tests and real native acceptance |

**Pre-Phase-6 is not marked complete because remote CI remains NOT VERIFIED.**

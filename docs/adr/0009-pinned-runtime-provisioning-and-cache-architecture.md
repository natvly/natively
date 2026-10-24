# ADR-0009: Pinned Runtime Toolchain Provisioning and Cache Architecture

**Status:** Proposed (Approved in Pre-Phase-6 Implementation Plan)

## Context

ADR-0005 selected Flutter Zero as Natively's initial execution, build, and development-tooling substrate. However, in Phase 4 and Phase 5:
- Developers and CI were required to manually clone Flutter Zero (`git clone https://github.com/knopp/flutter_zero.git`).
- Developers were required to configure `FLUTTER_ROOT` and add Flutter Zero's `bin` to `PATH`.
- Local paths to Flutter Zero checkouts could vary across machines.
- There was a risk of accidentally invoking an arbitrary globally installed Flutter SDK or an unverified revision.

Per `docs/ROADMAP.md` (Pre-Phase-6 gate):
- Application developers must NOT be required to install Flutter Zero manually, clone the repository, or configure `FLUTTER_ROOT`.
- Natively must own the exact compatible runtime/toolchain version.
- The runtime/toolchain is a Natively implementation detail.
- Build-time developer tooling and runtime artifacts must remain strictly separated.

## Decision

1. **Authoritative Runtime Manifest**:
   Define an authoritative runtime manifest (`packages/natively_cli/lib/src/manifest/runtime_manifest.json` and typed Dart representation `RuntimeManifest`):
   - Flutter Zero Git Remote: `https://github.com/knopp/flutter_zero.git`
   - Exact Flutter Zero Revision: `851a7be53b09c99a7ca52a5f32e5b627592ba1de`
   - Flutter Engine Revision: `4d75e2f08def56953383c330651a2101544b8836`
   - Compatible Dart SDK Version: `3.14.0-95.1.beta`
   - Engine Storage Base URL: `https://engine.flutter0.dev`
   - Manifest Schema Version: `1.0.0`
   - Pinned Natively Version: `0.1.0`

   **Re-pin, 2026-10-20 (owner instruction "Fix CI" on PR #23):** the engine
   storage host stopped serving artefacts for engine `4d75e2f…`. Every older pin
   now returns HTTP 404 and only Flutter Zero's latest engine is downloadable.
   The manifest now pins Flutter Zero `c61ae743ad8c7cf5ebd3152dd62442708f9987c7`,
   engine `b62b9c7c4cbc13604b7b1dba48f9cd157e814671` and runtime Dart SDK
   `3.15.0-37.0.dev`. The revisions listed in this decision are the original
   values. The provisioning architecture is unchanged. Because the host keeps only
   the latest engine, any pin can become undownloadable without a repository
   change; that availability risk is recorded here, not solved.

2. **Deterministic User Cache**:
   Maintain a local user runtime cache under:
   ```text
   ~/.natively/
   └── runtimes/
       └── <runtime-id>/
           ├── flutter-zero/
           └── metadata.json
   ```
   (Configurable via `NATIVELY_CACHE_DIR` for hermetic testing and CI).

3. **Atomic Provisioning and Integrity Verification**:
   - Provisioning clones or fetches into a temporary staging directory (`.tmp_<random>`) under `~/.natively/runtimes/`.
   - Verification checks:
     - `git rev-parse HEAD` matches the pinned revision `851a7be53b09c99a7ca52a5f32e5b627592ba1de`.
     - Required tooling binaries (`bin/flutter`, `bin/cache/dart-sdk`) exist and are executable.
   - Upon successful verification, `metadata.json` is written and the staging directory is atomically moved to `<runtime-id>`.
   - Incomplete, corrupted, or interrupted installations are detected via metadata and revision checks and cleanly repaired without manual user intervention.

4. **Canonical CLI Workflow**:
   `packages/natively_cli` provides the standard developer workflow:
   ```bash
   natively create <app_name>
   cd <app_name>
   natively run
   natively build <platform>
   ```
   - `natively create`: Scaffolds a complete project with public `runApp()` entrypoint, iOS and Android host configurations, with no machine-specific absolute paths or checked-in Flutter Zero SDK.
   - `natively run`: Resolves the pinned runtime from cache (provisioning if absent), prepares local platform configs (`android/local.properties` and iOS xcconfigs pointing to the managed runtime), and runs the app on simulator/emulator or device.
   - `natively build`: Invokes the managed toolchain to compile distributable platform artifacts (APK, iOS app) without bundling developer toolchain sources.

5. **Developer Toolchain vs. Runtime Bundle Separation**:
   The full Flutter Zero checkout resides only in `~/.natively/runtimes/`. Built application packages contain only the compiled Dart kernel/AOT snapshot, Natively native host libraries, and required engine binaries.

## Consequences

### Positive
- Zero manual setup required: no `git clone`, no `FLUTTER_ROOT`, no manual revision matching.
- Exact reproducibility: every machine and CI runner builds against the identical pinned toolchain.
- Cold caches download deterministically; warm caches execute immediately.
- Projects can be located anywhere on disk, including paths with spaces.

### Negative / Costs
- Initial cold run requires downloading the pinned toolchain into the user cache (~1-2 min depending on network).
- CLI package must maintain download, caching, verification, and process orchestration logic.

## Reversal Conditions

This ADR may be updated if Natively replaces Flutter Zero with a standalone Natively runtime substrate or distributes precompiled single-binary engine toolchains.

## Repair clarification (ADR-0011)

ADR-0011 supersedes the direct-directory activation representation above with
verified private generations and a single active-link rename. Legacy directory
migration is rollback-safe but not crash-atomic. Verification is identity and
completeness validation, not per-binary cryptographic verification. `NATIVELY_HOME`
sets the parent of `runtimes`; `NATIVELY_CACHE_DIR` overrides the runtimes directory.
Generated applications use the unpublished source-snapshot model in ADR-0010.

### Approved tooling correction amendment (ADR-0039)

[ADR-0039](0039-wireless-debugger-runtime-correction.md) permits one explicitly
identified, checked-in Flutter Zero tooling patch while retaining the base and
engine pins. Its digest participates in runtime identity; verification permits
only the exact approved tracked diff. It does not permit arbitrary dirty SDKs.

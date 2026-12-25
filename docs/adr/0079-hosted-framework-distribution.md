# ADR-0079 — Hosted framework and remote SDK distribution

Status: Transition in progress. The owner selected pub.dev, remote distribution
and Flutter-style commands. ADR-0010 remains the active generation contract until
replacement acceptance. The licence decision is recorded below.

Stage the runtime dependency closure of natively from one workspace revision.
Use compatible hosted ranges and check all resolved versions against the SDK before combining framework
layers. Publish dependencies first. Exclude development packages and keep
third-party notices and bundled assets. Test using an isolated hosted resolver.
The ten hosted workspace manifests declare their public repository and omit
`publish_to` so pub.dev can verify them against the default branch. Keep the
CLI and plugin skeleton private. Release archives include runnable examples.

Distribute the CLI, platform hosts, templates and pinned runtime manifest as a
matched release. Preserve ADR-0009 provisioning and ADR-0011 atomic activation.
The installed CLI must resolve host compatibility against the application's
actual Pub selection before building. Reject mismatches before native startup.
Keep app identifiers in generated host glue outside the shared installation.

Use natively upgrade for the installed toolchain and natively pub upgrade for
package resolution. Preserve lockfiles. No sdk subcommands or custom Pub fork.
Before replacing source generation, verify installation outside the checkout,
offline reuse, rollback after failed upgrade, existing app migration with local
edits protected, and two independently named Android and iOS applications.

The installed distribution uses a packaged template inventory instead of Git.
A generated project records the shared host contract; pub get, run and build
resolve a disposable .dart_tool/natively link from the installed CLI. Compile
the four existing JNI exports with per-target CMake definitions. No mutation of
shared sources or change to native signatures. Source-checkout development
continues using ADR-0010 during the transition.

The maintainer selected Apache-2.0 and the existing GitHub repository for
distribution. The initial macOS installer uses the existing stable development
Dart prerequisite, HTTPS GitHub Releases and a matching SHA-256 sidecar.
Checksums detect corruption, not a compromised release account. Activate only
after a successful CLI smoke test, keeping the prior generation available.
Use the same installer for first installation and natively upgrade.

### Documentation patch compatibility

The 0.1.1 distribution admits 0.1.0 and 0.1.1 framework packages together.
The patch changes package metadata, examples and Dartdoc only in the ten
hosted libraries. No native signature, dependency direction or host behavior
changes. Reject other versions before building. Existing 0.1.0 installations
must upgrade the CLI before resolving newer transitive packages. Retain
pubspec.lock on existing apps. Verify the documented pair with real package
manifests and a mismatched version before releasing.

### Phase 15 public release

The maintainer requires PR checks before merge and automatic publication after
the merged revision passes CI. A release updates the CLI and ten packages
together. Version 0.2.0-beta.1 requires matching native hosts. The previous exception
for 0.1.0 on 0.1.1 does not extend across this boundary. Android and iOS are
the only supported application targets. The macOS SDK installation prerequisite
does not indicate macOS app support.

GitHub verifies the merged main revision, creates its version tag and dispatches
a workflow on that tag for pub.dev OIDC. The publishing job must recheck the
SHA and both suites before uploading. Publish dependencies first, verify the
remote package contents, then publish the SDK assets on GitHub. A rerun can
resume a partial upload only if the already published files match.

## 2026-12-12 — shared projects from a checkout CLI

The owner requires ordinary create to use the distributed SDK even when a
path-activated CLI shadows the installed executable. This supersedes the
ADR-0010 snapshot default. Generate app files only. Pin the hosted packages
to the active installation and use shared-v1 for all new projects. A checkout
resolves the installer's current generation. An installed CLI stays bound to
its own generation. Fail clearly if no installation exists. Keep existing
unmarked applications unchanged.

The original 0.1.1 installation contains the old demo inventory. For that
release only, the checkout supplies the clean app template without the later
NativelyColor.swift and refresh Gradle references. Keep its installed native
sources immutable. New installations own their complete templates. Verify
with real pub.dev resolution and both native builds.

## Windows host support for Android

The maintainer requested one installation workflow on macOS and Windows.
Windows support remains pending end-to-end acceptance.

Use the same standalone install.dart and stable Dart prerequisite on both
hosts. On Windows select the ZIP with a batch launcher and verify its
matching SHA-256 sidecar. Keep a stable bin directory on Path. The same
installer runs through the existing upgrade command.

Use Flutter Zero's Windows launcher and the artifacts for the pinned engine.
Natively continues to select, verify and cache the matching runtime. Windows
requires an explicit host selection for the launcher, Dart and Android AOT
binaries. Availability of the archives establishes a prerequisite for the port.

### Activation and shared host sources

Dart 3.13.2 uses Windows symbolic links. Replacing a directory link removes
the old link before renaming the new one. That fails the atomic replacement
invariant in ADR-0011. Windows should select a verified runtime generation
through a small file stored in the cache. After verification, atomically
replace that file with a same-volume rename under the existing provisioning
lock. Existing launches already use resolved generation paths. Keep the
previous generation until prune and validate that the selected directory is
inside the cache. Confirm replacement and rollback on Windows before relying
on this mechanism.

For generated Android projects use an ordinary Windows directory junction at
.dart_tool/natively. This preserves the existing shared-v1 path consumed by
Gradle and CMake without exposing machine-specific paths in authored files.
Only bind after verifying the resolved framework packages. Keep the junction
disposable and preserve non-link entries.

Release Windows support after a cold install on Windows verifies project
creation, dependency resolution, launch on Android and a release APK build.
Check repair on Windows without administrator or Developer Mode requirements.
The release candidate stays local until those checks pass.

# Natively CLI reference

**0.2.0-beta.2 is a preview for iOS and Android.** To try it, download
`install.dart` from the matching [GitHub prerelease](https://github.com/natvly/natively/releases)
and run `dart install.dart` on macOS or Windows x64. New apps pin `natively` to `0.2.0-beta.2`
and resolve dependencies automatically. The stable installer
stays on the stable channel. The beta installer follows beta releases.

## Install on Windows

Windows x64 supports Android development. Choose a release that includes
`natively-sdk-windows.zip` and its SHA-256 file. Download only the matching
`install.dart`. The installer downloads and checks the ZIP itself.

Install Dart 3.13 or later in the Dart 3 series, Git for Windows, JDK 17,
and the Android SDK with platform 37, command-line tools and platform-tools.
Set `ANDROID_HOME` to the SDK directory and add platform-tools to Path.
Use PowerShell in the directory containing the installer.

```powershell
dart install.dart
$env:Path = "$env:USERPROFILE\.natively\sdk\bin;$env:Path"
natively --version
natively doctor
natively create hello
cd hello
natively build apk --debug
natively devices
natively run -d <device-id>
```

Replace `<device-id>` with a connected Android device ID. Add
`%USERPROFILE%\.natively\sdk\bin` to your user Path for future terminals.
Run `natively upgrade` to update. iOS builds require a Mac with Xcode.
Windows desktop apps are outside this SDK's targets.

## Install on macOS

The CLI supports Dart 3.12 or later in the Dart 3 series. The starter app requires Dart 3.13 or later. The project verifies
against Dart 3.13.2. Download and inspect the installer attached to the
[latest stable SDK release](https://github.com/natvly/natively/releases/latest).
It downloads the matching SDK archive over HTTPS and verifies the release
checksum before activating a new installation.

```sh
dart install.dart
export PATH="$HOME/.natively/sdk/current/bin:$PATH"
natively --version
natively doctor
```

Add the PATH line to your shell profile to keep it across sessions.
Use `natively upgrade` to update the shared SDK. It retains the previous
installation and leaves project dependencies alone. To move a hosted app
to the new version, update `natively` and any directly imported framework packages
in the app's pubspec to match the SDK, run `natively pub get` and rebuild. Use
`natively pub upgrade` to refresh dependencies within their current constraints.

For an app created with 0.1.0, keep `pubspec.lock` and run `natively upgrade`
before refreshing dependencies. The 0.1.1 SDK accepts both 0.1.0 and 0.1.1
packages. The 0.1.0 SDK rejects even a transitive dependency on 0.1.1.

## Create, resolve, run and build

```sh
natively create "My Counter"
# Or choose your own reverse-DNS organization:
# natively create "My Counter" --org com.acme
cd "My Counter"
natively run -d <device-id>
natively build apk --debug
natively build ios --debug --simulator
natively build appbundle --release
natively build ipa --release
```

The installed CLI creates Android and iOS projects with app-specific identifiers.
It pins the framework packages from pub.dev and shares native host sources
through a generated `.dart_tool/natively` link. Check in `.natively-host` and
`pubspec.lock`. Run `natively pub get` after cloning or cleaning. The CLI
checks all resolved framework versions before linking the host.

Creation resolves packages automatically. Use `natively create hello --no-pub`
to defer resolution and linking until `natively pub get`. A checkout CLI uses
the installed SDK too. Existing vendored projects retain their local snapshot
until migrated.

Application identifiers default to `com.example.<appname>` for both Android and
iOS. The app-name segment is derived from the Dart package name with underscores
removed. Use `--org` to set the reverse-DNS organization prefix, for example:

```sh
natively create "My Cool App" --org com.acme
```

This creates the Dart package `my_cool_app` with Android/iOS application identifier
`com.acme.mycoolapp`. Organization values are normalized to lowercase and must use
reverse-DNS segments containing letters and digits, such as `com.example`,
`com.acme`, or `ng.com.adeal`.

The generated entry point selects the canonical Counter acceptance application.
Its Counter composes `Center`, `Padding`, `Column`, `Text` and `Button`; the
200-pixel button width is an example constraint, not a fixed application viewport.
Replace the generated application content with your own public widget tree. See
the [application guide](DEVELOPER_GUIDE.md) and
[supported surface](SUPPORTED_SURFACE.md) for current experimental behavior and
platform limitations.

`run` and `build` resolve and verify the managed runtime before invoking it.
They pin the engine artifact content hash and storage origin as well as the
Flutter Zero revision. The underlying tooling generates local SDK configurations;
the CLI does not overwrite `local.properties` or `Generated.xcconfig` with
incomplete values. `build` accepts `apk`, `appbundle`, `ios` and `ipa`; unsupported
targets fail explicitly. All four targets use the same asset/link preparation,
verified runtime, environment and exit-status handling. Remaining arguments are
forwarded unchanged to the managed toolchain, including `--target`/`-t`,
`--flavor`, `--build-name`, `--build-number` and platform-specific options. The
managed toolchain validates options and the project's flavor/export configuration.

`appbundle --release` produces an Android App Bundle, normally under
`build/app/outputs/bundle/release/`. Signing uses the application's existing Gradle
configuration; the generated baseline uses debug signing and is not configured
for Play publication. `ios` retains its app-build behavior (including
`--simulator`); `ipa` archives a device app and attempts an IPA export, normally
under `build/ios/archive/` and `build/ios/ipa/`. Export requires an appropriate
existing development team, signing identity, provisioning and distribution
configuration. Natively does not supply or alter these settings.

```sh
natively build appbundle --release --target lib/main.dart --flavor production \
  --build-name 1.2.3 --build-number 42 --target-platform android-arm64
natively build ipa --release --target lib/main.dart --flavor production \
  --build-name 1.2.3 --build-number 42 \
  --export-options-plist /path/to/ExportOptions.plist
# Alternatively, select a managed-toolchain export method:
# natively build ipa --release --export-method development
```

Use only flavors and export settings already configured by the application owner.
`ipa --no-codesign` can produce an unsigned archive for analysis; it skips IPA
export and is not a successful distributable build. Inspect the build log and
artifacts: some managed-toolchain export failures can return zero after a
successful archive. Natively preserves that exit status. A simulator app, unsigned
archive or successful debug build does not establish signing or store distribution.

### Native font assets

Asset synchronization reads application and dependency `flutter.fonts`
declarations without changing them. Fonts needed only by native hosts may use
the same block-list face syntax under `natively.fonts`; these enter Natively's
`font_manifest.json` without asking Flutter to package another copy.

Natively's built-in Material Icons use `natively.fonts`. Android loads the single
copy at `natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf`
through the native manifest. Its CC BY 4.0 license and font notice are alongside
it. iOS uses SF Symbols and excludes this specific built-in font, font license
and font notice. Both platforms retain the separate generated Dart identities
notice and Flutter BSD license. Application and other-package fonts and notices
are preserved, including fonts with the same family or filename.

Managed directories and manifests are replaced on every synchronization. This
runtime does not track dependency pubspecs as Flutter asset inputs. To migrate
an incremental build, synchronization removes the exact old Material font output
recorded by a Flutter asset stamp when its old package-family manifest entry is
present. The missing output makes the managed asset target regenerate manifests
and clean obsolete outputs; Gradle/Xcode then stage the updated bundle. Only
outputs inside the project are eligible. There is no post-build archive editing. A legacy vendored
application keeps its own SDK snapshot. It must receive the updated package
pubspec and assets to adopt this packaging change; running a newer CLI alone
does not update its snapshot.

## Runtime cache

Precedence, highest first:

1. Explicit `RuntimeCache(cacheRoot: ...)` in tooling/tests.
2. `NATIVELY_CACHE_DIR`: the runtimes directory itself.
3. `NATIVELY_HOME/runtimes`.
4. `$HOME/.natively/runtimes`.

No user-supplied `FLUTTER_ROOT` or global Flutter installation is required.
`NATIVELY_LOCAL_FLUTTER_ZERO` is an optional local source used for testing; it
receives the same revision and completeness checks and never bypasses validation.

| Command | Actual behavior |
|---|---|
| `runtime info` | Shows pinned identities, cache location and installed/verified status. |
| `runtime info --machine [--ensure]` | Emits the SDK path, verification status and managed environment as JSON. `--ensure` uses the normal cache provisioning path and sends progress to stderr. |
| `runtime verify` | Checks manifest metadata, actual Git HEAD and tracked-file cleanliness, engine content identity/stamps, embedded Dart version, executable tooling and required artifact files. Returns nonzero if missing or invalid. |
| `runtime repair` | Stages and provisions a complete replacement with `precache`, writes metadata, verifies it, then activates it. |
| `runtime list` | Lists public runtime entries; private staging/generation directories are excluded. |
| `runtime prune` | Deletes inactive runtime entries and unreferenced generations; protects the active runtime/generation. |
| `runtime prune --force` | Explicit, noninteractive authorization to remove every runtime entry, including the active one. Do not run while builds use superseded generations. |

Verification is identity and completeness validation, **not cryptographic
checksum/signature verification of every installed binary**. Git metadata is
required. A metadata-only installation is invalid. Runtime precache provides
Dart and engine artifacts; Android SDK, JDK, Xcode, Gradle dependencies and
application pub dependencies have their own installation/build requirements.

New installations use verified generation directories and a relative active
symlink. Repair atomically renames a new link over the active link (ADR-0011).
Old generations remain until prune. Commands receive resolved generation paths.
Legacy real-directory migration preserves a backup and rolls back ordinary
activation failures; that one-time migration is not a crash-atomic exchange.
Provisioning is serialized within the process and with a filesystem lock.

## Development SDK commands

`format [paths/options]`, `analyze [paths/options]`, `pub <arguments>` and
`test [paths/options]` use `NATIVELY_DART`, if supplied, otherwise the Dart
executable running the CLI. They validate the stable supported SDK range before
execution. They do not blindly execute `dart` from PATH and do not substitute
Flutter Zero's beta SDK. For canonical formatting/verification use Dart 3.13.2.

`test` runs Dart tests only. `test --native` exits 64 with a clear unsupported
message. Real native acceptance uses `connectedDebugAndroidTest` and simulator
XCTest; Gradle unit/Robolectric tests are a separate layer. Generated build
acceptance is handled by `tool/accept_generated.sh`. Its default cold mode uses
an isolated empty `NATIVELY_HOME` and exercises runtime provisioning; local
development can use `tool/accept_generated.sh <ios|android> --warm` to reuse the
existing verified managed runtime without running `runtime repair`. Platform CI
keeps the default cold mode, then uses `tool/smoke_launch_generated.dart` to
prove the generated app actually launches through `natively run`. See
`.github/workflows/platform-ci.yaml`.

## Diagnostics and maintenance

`doctor` reports ready, warning and blocking checks for the manifest,
development Dart, managed runtime, Xcode/simulator availability on macOS,
Android SDK/platform 36, NDK 28.2.13676358, CMake 3.22.1, adb, Java 17+ and
project Gradle wrapper files. It does not execute a Gradle build. Missing
mandatory Android components are blocking. An absent managed runtime is a
warning because run/build provisions it. No Podfile/CocoaPods dependency exists
in the generated baseline. Signing, SDK licences, device trust and every possible
platform configuration are not certified by doctor; successful builds and native
tests remain required.

`devices [--machine]` returns normalized iOS/Android device information. Managed
runtime discovery requires successful verification; platform tool discovery is
available as a fallback. Malformed discovery output is reported as an error.

`clean` removes project build and dependency-resolution artifacts, never the
runtime cache. Failed removals return nonzero. `--all` is unsupported.

`version` (also `--version`/`-v`) reports CLI/framework/runtime identities.
`--help`/`-h` displays command or runtime subcommand usage.

## VS Code

The [Natively extension](../tool/vscode/README.md) resolves the managed runtime
through the CLI. F5 can launch an ordinary Natively project through
`natively run` with the device selected in VS Code.

### Android launch breakpoints

Android apps created from the current template pass the embedding's
`FlutterShellArgs.fromIntent(intent)` to their first `FlutterEngine` in
debuggable builds. Android scaffolds created before this change need the same
update to honor the managed runner's startup pause:

1. Keep `startInitialization` in `Application.onCreate`. Remove early
   `ensureInitializationComplete(..., null)` calls from the application and
   activity.
2. At the existing first engine creation, pass
   `FlutterShellArgs.fromIntent(intent).toArray()` as the second
   `FlutterEngine` argument only when
   `applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE` is nonzero.
   Use `null` in other builds. The engine completes initialization with the
   supplied VM flags.

The [canonical Android activity](../templates/app/android/app/src/main/kotlin/com/natively/counter/MainActivity.kt)
shows the mapping. The Dart entry point still starts after the root view is
ready.

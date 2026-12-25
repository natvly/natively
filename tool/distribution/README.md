# Hosted framework release

The development hosts are Windows x64 for Android and macOS with stable Dart 3.12 or newer in the Dart 3
series. Android and iOS use the managed runtime pinned by the CLI. The
distribution target is https://github.com/natvly/natively/releases.

## Rehearsal

Run from the workspace root with dependencies resolved. The test uses a
disposable Pub cache and loopback server. No public upload is performed.

```sh
dart tool/distribution/verify.dart --publish-check --build
```

The test installs the archive, repeats installation, rejects a bad checksum,
changes generations, creates two projects and resolves hosted dependencies.
It checks lockfile reuse offline and rejects an incompatible framework.
It builds the first app for Android debug and iOS Simulator. Local registry
ports produce percent-escaped cache names that the managed kernel compiler
double-decodes. The test uses a simple cache alias for those builds after
iOS configuration. Run the real pub.dev build separately before declaring
the public installation verified.

### Windows Android acceptance

Build the Windows release archive from a checkout with Dart dependencies
resolved. Use a Windows x64 machine with stable Dart, Git, the Android SDK,
JDK 17, adb on Path, and an existing connected emulator or Android device.

```sh
bash tool/distribution/archive.sh /tmp/natively-windows-release --windows-zip
```

Copy the resulting ZIP and its SHA-256 sidecar to the Windows machine. Run
the acceptance driver from the same source revision with that directory and
the connected device serial.

```powershell
dart tool/distribution/accept_windows.dart C:\acceptance\release emulator-5554
```

The driver serves the candidate SDK locally and runs the same installer
implementation used by install.dart. It verifies a repeat install, rejects a
bad checksum, creates the starter with hosted dependencies, provisions the
runtime, launches the debug app, then builds and launches the release APK.
Record the Windows result before publishing a release with Windows support.

## Automated beta release

Use a pull request with matching beta versions in the CLI, runtime manifest
and ten hosted packages. All checks must pass before merging. Both
workflows run again on main. The release workflow verifies the merge commit,
creates its version tag and dispatches the tagged job in the pub.dev environment.
It publishes in dependency order, verifies each archive and creates a GitHub
prerelease with the installer and a checksummed SDK archive for each
development host. A retry accepts an existing
package only when its contents match the candidate.

## After publication


Download and inspect the release's install.dart. Run `dart install.dart`
on macOS or Windows and add the printed bin directory to PATH. Check `natively --version`,
`natively doctor`, then `natively create hello`. Creation resolves packages
and links the shared SDK. Use `--no-pub` to defer both until you run
`natively pub get`. Verify the generated app with
`natively build apk --debug` and `natively build ios --simulator --debug`
in hello. Subsequent `natively upgrade` updates the shared SDK. Existing
projects retain their package pins. The starter depends directly on
`natively`, which brings in `natively_widgets` transitively. Align
the app's `natively` version with the installed release and run
`natively pub get` before building. Older vendored projects still use
their own hosts and require a separate migration.

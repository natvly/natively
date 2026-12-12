## Create and run a project

Follow [Getting started](/getting-started/#create-and-run-the-app) to put the CLI on your path and create an app. From the app directory, run `natively pub get` to resolve dependencies and `natively devices` to find a device ID.

Run `natively run -d DEVICE_ID` with that ID. Press `r` for hot reload or `R` for hot restart while the command is attached to the app.

## Build a debug app

| Target | Command |
| --- | --- |
| Android APK | `natively build apk --debug` |
| iOS simulator | `natively build ios --debug --simulator` |

Use `natively build --help` to see available targets and arguments. For a signed build, configure signing for the generated Android or iOS project and use the target required by your distribution workflow.

## Build a distribution artifact

Use the target for the artifact your distribution channel accepts. Run the command from the generated app directory after configuring the project's distribution signing.

| Target | Command | Check after the build |
| --- | --- | --- |
| Android App Bundle | `natively build appbundle --release` | Find the bundle under `build/app/outputs/bundle/release/` for the default flavor and verify its signing identity. |
| iOS IPA | `natively build ipa --release` | Inspect the export result under `build/ios/ipa/`. An archive under `build/ios/archive/` can exist even if export fails. |

Pass a supported export option or flavor when your project requires it. The tools use your existing signing configuration. Test the final artifact on its target platform using [the app verification guide](/test-your-app/#exercise-the-build-you-will-ship).

## Diagnostics and maintenance

Run `natively doctor` if the CLI cannot locate tools or run on a device. Run `natively version` to check the CLI and runtime versions. If an existing app behaves differently from a newly created one, compare their bundled SDK snapshots.

## Sign an Android App Bundle

1. Set the release app's `applicationId` in the generated Android app module. Open `android/` in Android Studio and create or select the upload keystore for this app.
2. Point the app module's release Gradle signing configuration to that key. The generated starter uses debug signing. Keep passwords and keystore material outside version control. Register the upload certificate in the distribution channel as required.
3. Build from the project root and inspect the resulting bundle's signer. Use your actual output path for a custom build variant.

```sh
natively build appbundle --release
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

Compare the signer to the configured upload certificate. Play App Signing signs the installable APK with the app signing certificate. Use that distributed certificate when you set up Android App Links for a Play-delivered app. [Android signing guide](https://developer.android.com/studio/publish/app-signing)

## Export a signed iOS app

1. Open `ios/Runner.xcworkspace` in Xcode. Set the Runner target's bundle identifier and development team. Configure Signing & Capabilities for the intended distribution and confirm that the selected profile has the app's capabilities.
2. Run `natively build ipa --release` from the app directory. Use `--export-options-plist /path/to/ExportOptions.plist` when your project needs the explicit export settings from a matching Xcode distribution workflow. Choose one export configuration for the intended channel.
3. Check the archive in `build/ios/archive/` and the exported IPA in `build/ios/ipa/`. If the archive exists but no IPA is present, inspect the export diagnostics and correct signing or provisioning. Test an install from the same signed distribution channel before release. [Xcode distribution guide](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases)

If the app opens links, complete [production-domain association and verification](/navigation/#verify-production-universal-links-and-app-links) with the final app identities.

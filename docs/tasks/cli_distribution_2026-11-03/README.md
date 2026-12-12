# CLI distribution builds and sample release size — 2026-11-03

`natively build appbundle --release` and `natively build ipa --release` now use
the existing `BuildCommand` path. The sample AAB and signed App Store IPA both
built successfully. The IPA is 10,055,495 bytes; its uncompressed application is
10,273,274 bytes. The IPA also contains separately measured upload symbol files.

## Configuration and scope

Measurements are from `examples/sample` in
`/Users/binemmanuel/Projects/natively (antigravity)`, without agent-made
application-code, bundle-ID, signing, provisioning or distribution-setting edits.
The owner updated the signing team, accepted Apple's agreement, and changed the
iOS bundle identifier between retries.

| Setting | Measured configuration |
| --- | --- |
| CLI checkout | `f74d531feee79bd8b778dce88cdd8e85a5fef654` plus this local CLI change |
| Sample framework | Existing `natively_sdk` local source snapshot, provenance `f02958c46d1b4b97585bb14f69e7ce864794d173`; includes its original local changes, not a published release or the current root framework tree |
| Entry/version/mode | `lib/main.dart`, `0.1.0+1`, Release; no flavor, target override or export override |
| Sample UI/assets | Native AppBar/adaptive icon, text and colored boxes; `natively.assets: [assets/]` directory empty; package icon assets still discovered |
| Flutter Zero revision | `c61ae743ad8c7cf5ebd3152dd62442708f9987c7` |
| Engine revision | `b62b9c7c4cbc13604b7b1dba48f9cd157e814671` |
| Tool patch | `f98b486b54eb4fa6237be0c29842fd0ef5c76412` |
| Runtime Dart | `3.15.0-37.0.dev`; verified managed cache |
| Repository verification Dart | `3.13.2` from the existing Flutter 3.47.2 oracle installation |
| Android | `com.example.sample`; Gradle 9.3.1 / AGP 9.1.1; Java 17.0.14; SDK min 24 / target+compile 36; NDK 28.2.13676358 |
| Android architectures/signing | `armeabi-v7a`, `arm64-v8a`, `x86_64`; existing release configuration uses debug signing, not Play publication signing |
| iOS | Xcode 27.1 (27A9275), scheme Runner, iphoneos Release, deployment target 15.0; owner-updated `com.natively.example.sample`; arm64 in Runner, App and Flutter binaries |
| iOS archive signing | Latest retry: owner-configured team `7297224799`, automatic signing; initial attempts used saved team `9N3BRJ9TBD`; no agent-made project signing changes |
| iOS export | `app-store-connect`, destination `export`, automatic signing, Cloud Managed Apple Distribution; team `7297224799`; matching iOS Team Store profile; `stripSwiftSymbols=true`, `uploadSymbols=true`; version 0.1.0 / build 1 |

These sizes describe this sample's existing source snapshot. They do not measure
the concurrent root progress-indicator/AppBar work or Counter application.

## Size results

MB below means 1,000,000 bytes. Logical file lengths are not filesystem allocation,
runtime memory or installed size. ZIP payload columns exclude ZIP headers/signing
container overhead and are not bundletool download estimates.

| Artifact/measurement | Bytes | MB | Status |
| --- | ---: | ---: | --- |
| Android AAB file | 22,190,933 | 22.191 | Built; SHA-256 `cbb46ca8fa25b1a0032043569660627de0f329e021f8f180bfea5395578d4528` |
| Android device download estimate | 4,962,435 | 4.962 | bundletool 1.18.3, MIN=MAX; hypothetical arm64-v8a / API 36 / 420 dpi / English profile |
| Android installed size | — | — | Unmeasured; no device operated |
| iOS exported IPA file | 10,055,495 | 10.055 | Signed App Store export; includes Symbols/ upload files |
| iOS exported Runner.app, uncompressed | 10,273,274 | 10.273 | Sum of extracted regular-file lengths; excludes Symbols/ |
| iOS archived Runner.app, uncompressed | 10,279,666 | 10.280 | Pre-export app; excludes archive dSYMs |
| iOS app payload ZIP entries | 4,135,268 | 4.135 | Compressed Payload/ entries inside this IPA; not an App Store download estimate |
| iOS app-thinning estimate | — | — | No App Thinning Size Report produced by this App Store export |
| Actual App Store download / iOS installed size | — | — | Unmeasured |

The Android profile was supplied as JSON, not read from a device. `get-size total`
estimates compressed transfer for generated APKs; it is not a Play observation or
an installed-size measurement ([bundletool documentation](https://developer.android.com/tools/bundletool)).
IPA upload size, app payload ZIP bytes and actual App Store delivery are distinct.
App-thinning reports belong to the export workflow
([Xcode export files](https://help.apple.com/xcode/mac/current/en.lproj/deva1f2ab5a2.html)).

### Android contributions

| AAB entries | Logical bytes, all three ABIs | ZIP payload bytes |
| --- | ---: | ---: |
| Build metadata: native symbols and ProGuard mapping | 33,602,434 | 10,843,957 |
| Native libraries | 19,950,728 | 8,923,091 |
| Assets | 3,310,839 | 1,119,941 |
| DEX | 1,162,072 | 571,907 |
| Resources (`res/`, `resources.pb`) | 1,923,373 | 500,502 |
| Manifest, signatures, root files and bundle configuration | 295,928 | 100,341 |
| Entry totals | 60,245,374 | 22,059,739 |
| ZIP container overhead | — | 131,194 |

The last two ZIP-column rows sum to the AAB file length. Build metadata was absent
from the generated device APKs; reducing it would primarily reduce the upload
artifact, not device delivery. The largest single metadata entry was the
8,711,469-byte ProGuard map (812,005 ZIP bytes).

| Native library | arm64-v8a logical / ZIP bytes | armeabi-v7a logical / ZIP bytes | x86_64 logical / ZIP bytes |
| --- | ---: | ---: | ---: |
| Runtime `libflutter.so` | 4,721,504 / 2,147,558 | 3,551,520 / 1,947,734 | 5,119,864 / 2,263,994 |
| Dart AOT `libapp.so` | 1,770,456 / 695,618 | 1,933,896 / 798,554 | 1,835,992 / 707,199 |
| JNI host `libnatively_android.so` | 392,880 / 126,956 | 241,344 / 106,511 | 383,272 / 128,967 |

The generated arm64 APK contains only that ABI. The device's base-master APK
still contains both full Material icon fonts (verified byte-for-byte), plus
1,162,072 DEX bytes and 746,736 resource bytes. APK ZIP storage differs from AAB
storage: DEX/native libraries can be stored uncompressed. Neither the APK-file
sum nor these AAB contributions should be added to the 4,962,435-byte download
estimate.

### iOS contributions

| Exported application component | Uncompressed logical bytes | IPA ZIP payload bytes |
| --- | ---: | ---: |
| Flutter runtime framework, including data/resources/signature | 5,047,423 | 2,193,393 |
| Dart AOT executable (`App.framework/App`) | 1,865,872 | 746,451 |
| Runner native executable (including linked Natively Swift host) | 1,604,448 | 582,028 |
| App framework resources/assets | 1,650,203 | 558,464 |
| NativelyAssets | 583 | 397 |
| Other resources/signing | 104,745 | 54,535 |
| Total Runner.app | 10,273,274 | 4,135,268 |
| Symbols/ outside application | 25,489,148 | 5,903,101 |
| All IPA entries | 35,762,422 | 10,038,369 |
| ZIP container overhead | — | 17,126 |

The last two ZIP-column rows sum to the IPA file length. Symbols/ accounts for
about 59% of this upload's ZIP payload and is outside Payload/Runner.app. The
three symbol files map to Flutter (21,966,100 raw / 5,085,036 ZIP bytes), Runner
(2,800,564 / 591,681) and Dart App (722,484 / 226,384); UUIDs were independently
matched using `xcrun dwarfdump --uuid`. These upload files are not installed
application files; do not count them as user download or installed size.

Within the exported runtime framework, the executable is 4,069,456 bytes and
`icudtl.dat` is 864,880 bytes. The remaining 113,087 bytes include headers,
modules, plist and signature files. App framework assets include a
1,645,184-byte Material font (556,244 IPA ZIP bytes). Other app resources include
the 66,920-byte asset catalog. No additional third-party dynamic frameworks are
present. Runner/App/Flutter are arm64. The export's stripped and re-signed app is
6,392 bytes smaller than the archived app; use each measurement's stated scope.
`size -m` was diagnostic only (virtual segments/zero-fill are not file sizes).

### Findings and bounded opportunities

1. **Android font duplication is real.** Both
   `base/assets/flutter_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf`
   and `base/assets/natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf`
   contain identical 1,645,184-byte files, each occupying 556,244 AAB ZIP payload
   bytes. Both survive device APK generation. Investigate making the Flutter
   package-font and native asset paths share one packaged copy while preserving
   native font lookup, arbitrary admitted icons and licensing. These per-copy
   lengths are evidence, not a promised download/installed saving.
2. **iOS includes an unexpected Android icon font.** Existing native asset sync
   correctly omits it from NativelyAssets because iOS uses SF Symbols, but the
   managed toolchain still packages it under App.framework/flutter_assets via
   the package's Flutter font declaration. Assess platform-aware package-font
   packaging. Its observed contribution is 1,645,184 raw / 556,244 IPA ZIP bytes;
   a rebuild is needed to establish actual savings while preserving semantics.
3. **Runtime is substantial, but not the whole result.** It is the largest
   delivered native library and about 49% of the raw iOS app when its entire
   framework is counted. Android's largest AAB category is metadata, and the
   IPA's largest ZIP category is upload symbols. AOT code, the native host,
   assets, DEX and Android resources contribute separately.
   No symbol-level ownership or dependency-removal savings were inferred from
   file names alone. Any runtime/ICU or native-dependency trimming requires a
   separate compatibility investigation and a measured rebuild.
4. Restricting ABIs can reduce the AAB upload, but bundletool already selects one
   ABI for this device estimate; it is not evidence of equivalent user savings.
   Keep useful symbolication metadata. No source SDK checkout, Counter photos,
   heap dumps or debug probe/test payloads were found in the inspected asset lists.

No size optimization was implemented in this measurement session. These are
historical measurements of the sample snapshot above. Subsequent root commit
`0ca571962730d11909680c70023550df1c54fa79` removed redundant Material Icons
packaging; the duplication findings here are not a claim about the current root
framework. The 7 November repository review checks the measurement tooling and
report arithmetic without rebuilding or committing the sample application.

## iOS export verification and history

The latest unchanged command, `../../bin/natively build ipa --release`, archived
in 75.9 seconds and exported in 33.4 seconds with status 0. ExportOptions and
DistributionSummary confirm App Store Connect export, team `7297224799`, Cloud
Managed Apple Distribution signing and a matching profile for
`com.natively.example.sample`. The IPA passed `unzip -tq`; its extracted app passed
`codesign --verify --deep --strict`. No store upload was performed. Placeholder
app-icon/launch-image warnings remain; export itself succeeded.

| Attempt / owner action | Result |
| --- | --- |
| Initial, saved development identity | Archive succeeded; export failed account login / missing distribution identity and profile |
| Team set for Profile only | Release still used the old saved team; same export failure |
| Team set for Release | Correct team selected; export blocked by `PLA Update available` |
| Agreement accepted | Export reached identifier registration; `com.example.sample` unavailable to the team |
| Bundle identifier updated | **Archive and IPA export succeeded** for `com.natively.example.sample` |

The agent did not change the example, Xcode project, bundle identifier, signing
settings, export method, or Apple agreements. Project and sample Dart-source
checksums matched before/after this retry. Automatic provisioning/export was
performed by the existing managed Xcode path using the owner's configuration.

Earlier failures returned status 0 because pinned `build_ios.dart` counts a
successful archive as command success even when export fails. Artifact and
signature checks, rather than status alone, establish the latest IPA success.
No unsigned/simulator build is being counted as an export.

Local build logs: `ipa.log`, `ipa-retry.log`, `ipa-retry2.log`,
`ipa-retry3.log`, `ipa-retry4.log`, with adjacent status files. Latest protected
checksums: `ipa-retry4-protected-before.sha256`. The extracted exported app is
under `ipa-retry4-extracted/Payload/Runner.app` in the external evidence directory.
No IPA blocker remains in this verification; actual store processing/download,
app-thinning reports and installed size remain unmeasured.

## Reproduction and artifacts

Run from the repository root with the existing approved toolchain. No device is
needed. These commands use the same managed build pipeline as APK/iOS builds:

```sh
cd examples/sample
../../bin/natively build appbundle --release
../../bin/natively build ipa --release
cd ../..

# Repository analysis uses the canonical stable SDK, not runtime Dart.
verification_dart=/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart
size_task=docs/tasks/cli_distribution_2026-11-03
"$verification_dart" "$size_task/measure.dart" zip \
  examples/sample/build/app/outputs/bundle/release/app-release.aab
"$verification_dart" "$size_task/measure.dart" app \
  examples/sample/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app
"$verification_dart" "$size_task/measure.dart" ipa \
  examples/sample/build/ios/ipa/sample.ipa
ios_extract=$(mktemp -d /tmp/natively-ipa-size.XXXXXX)
unzip -q examples/sample/build/ios/ipa/sample.ipa -d "$ios_extract"
"$verification_dart" "$size_task/measure.dart" app "$ios_extract/Payload/Runner.app"
codesign --verify --deep --strict "$ios_extract/Payload/Runner.app"

# Use a local bundletool 1.18.3 standalone JAR; write large output outside Git.
size_output=$(mktemp -d /tmp/natively-release-size.XXXXXX)
curl --fail --location \
  https://github.com/google/bundletool/releases/download/1.18.3/bundletool-all-1.18.3.jar \
  -o "$size_output/bundletool.jar"
java -jar "$size_output/bundletool.jar" build-apks \
  --bundle=examples/sample/build/app/outputs/bundle/release/app-release.aab \
  --output="$size_output/sample-arm64.apks" \
  --device-spec="$size_task/evidence/device-spec.json"
java -jar "$size_output/bundletool.jar" get-size total \
  --apks="$size_output/sample-arm64.apks" \
  --device-spec="$size_task/evidence/device-spec.json"
xcrun lipo -archs \
  examples/sample/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app/Runner
```

`build-apks` used the existing local debug keystore, matching the sample's signing
status; no signing material is retained in this task. The downloaded JAR SHA-256
was `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`.
`measure.dart` reads `unzip -v` entry lengths, verifies candidate duplicate asset
contents byte-for-byte, or sums regular files without following symlinks.
Its AAB and IPA totals match independent `unzip -v` footers. Extracted IPA app
regular-file lengths independently match the IPA Payload/ entry logical-byte sum.
IPA SHA-256: `71e13e1bc2b3d3c08565464b1e6e04a2b905cc42891944840bd0201b71a273ed`.

| Artifact | Location |
| --- | --- |
| AAB | `examples/sample/build/app/outputs/bundle/release/app-release.aab` |
| Signed archive/app | `examples/sample/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app` |
| IPA | `examples/sample/build/ios/ipa/sample.ipa` |
| Export metadata (kept outside tracked evidence) | `examples/sample/build/ios/ipa/ExportOptions.plist`, `DistributionSummary.plist`, `Packaging.log` |
| Compact measurements | [Android](evidence/android-size.json), [device master APK](evidence/android-device-master.json), [iOS archive app](evidence/ios-size.json), [IPA](evidence/ios-ipa-size.json), [exported app](evidence/ios-exported-app-size.json), [device profile](evidence/device-spec.json) |
| Local logs, tool JAR, APK set, diagnostic Mach-O output | `/Users/binemmanuel/.codex/visualizations/2026/11/03/01a1a2a3-af63-7252-9e2c-c238d431c845/release-size/` |

Large artifacts, logs containing account details and signing material were not
added to the repository. No staging, commits or pushes were performed.

## Validation and implementation report

Owning module: `packages/natively_cli`. Only the build target allowlist and help
changed in production code. Existing APK/iOS behavior, asset/link preparation,
runtime resolution, process environment, inherited output and exit handling stay
on the same path. Unknown targets are rejected before project preparation.

Existing abstractions inspected:

- `BuildCommand` and `NativelyCommandRunner` — target validation and process dispatch.
- `RuntimeCache` / `RuntimeManifest` — verified managed toolchain and environment.
- `syncNativelyAssets` — application/package assets and native font filtering.
- `syncNativelyLinks` — native link configuration and Dart define.
- Existing asset-command fake runtime fixture — process-boundary assertions.

Reason a new abstraction is necessary:

- None. No production class, service, transport, pipeline or dependency was added.
  The task-local Dart helper only measures existing artifacts.

| Check | Result |
| --- | --- |
| Tests before implementation | New target/help tests failed as expected; existing APK/iOS path passed |
| Canonical Dart 3.13.2: `dart analyze` in `packages/natively_cli` | Clean |
| Canonical Dart 3.13.2: `dart test --reporter expanded` in `packages/natively_cli` | 103 passed |
| Process-boundary tests for all four targets | Correct `flutter build <target>`; assets and links exist before launch; exact target/flavor/version/platform/export-plist arguments including spaces; managed environment/cwd; exit 37 propagated |
| Help / unsupported target | New target help verified; `build web --release` returns 1 with `Unsupported build target: web` |
| Real sample App Bundle | `bundleRelease` succeeded; CLI status 0; artifact measured |
| Real sample IPA | Signed archive and App Store IPA export succeeded; status 0; valid ZIP and verified exported-app signature |
| Runtime integrity | `bin/natively runtime verify` passed |
| Measurement helper | Canonical format and analysis clean; independent ZIP footer total agrees |
| Protected files | Sample Dart-source/Xcode-project checksums preserved across final retry; owner's prior signing/bundle-ID edits retained; Counter untouched |

Run the CLI tests **from its package directory**: an initial root-directory run
failed two existing runtime-tooling fixture tests because their relative fixture
paths assume that directory. The subsequent canonical package run passed all 103.
No broader framework/native behavioral tests were necessary for this CLI-only
allowlist change. No simulator/emulator was created or physical device operated.
Concurrent Counter, Xcode, progress-indicator and unrelated tooling changes were
left untouched.

Flutter API verified: not applicable; no Flutter-like widget API changed.
Flutter baseline: repository oracle 3.47.2 / Dart 3.13.2; managed build runtime
revision recorded above. Intentional deviations: none introduced. Architecture,
ABI, layout, lifecycle and native interaction ownership are unchanged; no ADR
change is required. CLI owns preparation/dispatch; managed Gradle/Xcode owns
building and export, and the application's existing configuration owns signing.

Deferred: actual store download, installed sizes, app thinning, and follow-up
optimization experiments. Not admitted in this change: other CLI build targets. Flavors,
alternate entrypoints/version overrides and export-plist forwarding are covered
by focused tests; this unflavored sample was not altered to exercise them live.

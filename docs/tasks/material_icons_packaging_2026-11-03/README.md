# Material Icons final packaging — 2026-11-03

Fresh release APK, AAB, signed iOS app, archive application and exported signed
IPA pass the final-container checks in [artifact-inventory.json](artifact-inventory.json).
Android has one native-usable Material font; iOS has none. This is packaging
verification, not a new size report or App Store/device acceptance claim.

## Cause and change

`natively_widgets` previously declared its font under `flutter.fonts`. Flutter
packaged it in `flutter_assets`, and Natively's existing font synchronization
also copied it for the native Android loader. The iOS filter affected only
`NativelyAssets`, leaving Flutter's copy in `App.framework`. Its mixed notice
also incorrectly described an iOS-shipped font.

The package now declares this font under `natively.fonts`, using the existing
face parser, validation, manifest and synchronization destinations. Android's
production resolver still loads `natively_assets/<manifest asset>` through
`Typeface.createFromAsset`; its selector, file bytes and hash are unchanged.
Application/dependency `flutter.fonts` declarations remain supported and are
never rewritten. APK/AAB/iOS/IPA retain the same managed build path.

The font-specific credit is now `MaterialIcons_NOTICE.md`. iOS excludes only
the exact Natively-owned Material font, font license and font notice. The
separate `NOTICE.md` attributes generated Dart identities; `assets/FLUTTER_LICENSE`
contains the full existing Flutter BSD copyright, conditions and disclaimer.
The catalogue importer updates both license copies and `--check` verifies them.
Android's font notice points to its actual native asset path and adjacent license.
No generic notice filename or other-package font is filtered.

An incremental rebuild initially exposed another cause: this pinned runtime's
asset depfile does not track dependency pubspecs, so Flutter retained its old
font manifest without rerunning asset assembly. Asset sync now invalidates the
exact recorded old font output when the package declares it native-only and
the adjacent Flutter manifest still identifies the old dependency family.
Flutter's existing target then regenerates manifests and removes obsolete
outputs. Stamps are retained. Outputs outside the project, application bundles
and archives are protected. Managed Natively directories are still replaced
in full, removing stale fonts/notices/manifests. No SDK patch, alternate build
pipeline, final-archive editing or native renderer change was introduced.

Existing abstractions inspected:
- `syncNativelyAssets`, `_resolveFonts`, managed-directory replacement and manifests.
- `BuildCommand`, `RunCommand`, `CreateCommand` and managed runtime asset targets.
- Android `NativelyTextStyleResolver` and iOS SF Symbols admission in ADR-0038.
- Material catalogue/license importer and package asset declarations.

Reason a new abstraction is necessary: none; existing packaging owners are
extended. The added Kotlin class is a focused native regression test.

## Fresh evidence and inventory

Artifacts and raw logs are outside the repository, beneath:

```text
/Users/binemmanuel/.codex/visualizations/2026/11/03/01a1a2a3-af63-7252-9e2c-c238d431c845/material-icons-packaging/
```

The following paths are relative to that directory:

| Final artifact checked | Natively Material font copies | Font license / font notice | Code notice / Flutter BSD license |
| --- | ---: | --- | --- |
| `sample/build/app/outputs/flutter-apk/app-release.apk` | 1 | Both present | Both present |
| `sample/build/app/outputs/bundle/release/app-release.aab` | 1 | Both present | Both present |
| `sample/build/ios/iphoneos/Runner.app` | 0 | Both absent | Both present |
| `sample/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app` | 0 | Both absent | Both present |
| `sample/build/ios/ipa/sample.ipa` | 0 | Both absent | Both present |

Android font: `assets/natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf`
in the APK, with `base/` prefixed in the AAB. The manifest selects
`["natively_widgets","MaterialIcons",400,"normal"]`; its SHA-256 is
`d9865b671a09d683d13a863089d8825e0f61a37696ce5d7d448bc8023aa62453`.
The license and both notices are adjacent. All final Flutter font manifests
exclude the old package selector. iOS also has no obsolete combined attribution
in compressed Flutter `NOTICES.Z`. Its retained notices are under
`NativelyAssets/packages/natively_widgets/assets/` (inside `Payload/Runner.app/`
for the IPA).

Artifact SHA-256:

| Artifact | SHA-256 |
| --- | --- |
| APK | `62661ef84683a7311f57ea256bc119b7dfe025279faa444b390ac0804d4de668` |
| AAB | `bf9b92cd9c27447c06beded52e02e8ac3e41a3a316470eefc6893dac042a7c54` |
| IPA | `478c50d11c042fb5eda476087b13e5647aeed79fcc4fb20edb5b1cf8af9e602e` |

Configuration: Release, `lib/main.dart`, `0.1.0+1`, no flavor or export override.
Android includes armeabi-v7a/arm64-v8a/x86_64; iOS is arm64, bundle identifier
`com.natively.example.sample`. Managed Flutter Zero revision
`c61ae743ad8c7cf5ebd3152dd62442708f9987c7`, engine
`b62b9c7c4cbc13604b7b1dba48f9cd157e814671`, tooling patch
`f98b486b54eb4fa6237be0c29842fd0ef5c76412`. Canonical verification uses Dart 3.13.2.

The isolated sample retains the original local SDK provenance
`f02958c46d1b4b97585bb14f69e7ce864794d173`, plus only the package pubspec and
three notice/license files changed for this task. It is not the current root
framework snapshot. Baseline AAB and unsigned device-app builds populated old
Flutter outputs before the packaging update; subsequent builds were incremental.
The final `ios --release` was signed. `ipa --release` actually exported an
App Store Connect IPA using existing automatic signing, with
`stripSwiftSymbols=true` and `uploadSymbols=true`. Strict deep signature
verification of the extracted exported application returned 0. No signing,
provisioning, distribution or bundle-identifier setting was changed.

## Checks and reproduction

| Fresh check | Result |
| --- | --- |
| CLI package `dart test` | 104 passed |
| CLI package `dart analyze` | No issues |
| Focused asset suite | 17 passed; platform filtering, native-only/conventional fonts, notices, stale copies, outside-project/app/archive protection |
| Native release-APK font regression | 1 passed, Robolectric API 35 native graphics; production resolver reads the release APK itself |
| Native glyph inspection | `Icons.add` U+E047 and `Icons.sort` U+E5D2 render distinct visible expected glyphs at 48×48 |
| Material catalogue `--check` | 8,825 identities and matching BSD licenses verified |
| Final artifact verifier / catalogue importer analysis | No issues |
| Scoped Dart formatting / diff whitespace checks | Passed |

Native renders are at `sample/build/material-icons-packaging/material-e047.png`
and `material-e5d2.png`; the unit XML is under
`sample/build/app/test-results/testDebugUnitTest/`. No simulator/emulator/device
was created or operated. Robolectric uses a plain test Application and Android's
native font graphics; this does not establish physical-device acceptance.

Reproducing these particular builds requires the owner's **uncommitted sample**;
a clean checkout does not contain it. The release commands also used the
separate, uncommitted App Bundle/IPA CLI dispatch changes; those are excluded
from the Material Icons commit. APK and iOS app packaging use the pre-existing
targets. Artifact inspection can be repeated independently using the retained
files. Use a disposable external copy, never
overwrite the owner's active SDK or source. The retained external `sample/`
above contains the measured SDK snapshot; the owner's current sample has since
changed. A new copy validates packaging against that newer snapshot rather than
reproducing identical application binaries. With `repo` set to this checkout and
`app` to a new, empty external directory, the essential commands are:

```sh
export NATIVELY_DART=/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart
mkdir -p "$app"
rsync -a --exclude=build/ --exclude=.dart_tool/ --exclude=Pods/ \
  --exclude=.symlinks/ --exclude=.gradle/ --exclude=.cxx/ --exclude=ephemeral/ \
  "$repo/examples/sample/" "$app/"
widgets="$app/natively_sdk/packages/natively_widgets"
sed '/^resolution: workspace$/d' "$repo/packages/natively_widgets/pubspec.yaml" > "$widgets/pubspec.yaml"
for name in NOTICE.md MaterialIcons_NOTICE.md FLUTTER_LICENSE; do
  cp "$repo/packages/natively_widgets/assets/$name" "$widgets/assets/$name"
done
cd "$app"
"$NATIVELY_DART" run "$repo/packages/natively_cli/bin/natively.dart" pub get
for target in appbundle apk ios ipa; do
  "$NATIVELY_DART" run "$repo/packages/natively_cli/bin/natively.dart" build "$target" --release
done
cd "$repo/packages/natively_cli"
"$NATIVELY_DART" test
"$NATIVELY_DART" analyze
cd "$repo"
bash native/android/tests/run_material_icons_packaging.sh "$app" "$app/build/app/outputs/flutter-apk/app-release.apk"
"$NATIVELY_DART" run tool/generate_material_icons.dart --check
"$NATIVELY_DART" run docs/tasks/material_icons_packaging_2026-11-03/verify_artifacts.dart \
  "$app/build/app/outputs/flutter-apk/app-release.apk" \
  "$app/build/app/outputs/bundle/release/app-release.aab" \
  "$app/build/ios/iphoneos/Runner.app" "$app/build/ios/ipa/sample.ipa" \
  "$app/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app"
```

Signing prerequisites remain owner-provided. The sample source/signing project,
Counter example and concurrent work were not edited by this task. Concurrent
changes to the original sample's SDK, generated outputs and home page were
observed during validation and were left intact; this evidence uses the isolated
earlier snapshot. No changes were copied back. There are no remaining packaging
or export blockers in this validation.

Only source, tests, documentation and sanitized inventory are retained here.
The entire `examples/sample/`, APK/AAB/IPA/archive outputs, PNG renders, signing
material and raw signing logs are excluded from the Material Icons commit.
No staging, commit or push was performed during release verification. Subsequent
commit validation reruns the focused packaging tests and analysis against an
export of the staged snapshot; release builds and native renders are reused
from the evidence above, without device operations or another release build.

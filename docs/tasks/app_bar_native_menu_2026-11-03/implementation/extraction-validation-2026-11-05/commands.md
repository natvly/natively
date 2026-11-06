# Executed completion commands

All new writes are in the existing external validation area. These commands use existing tools and source snapshots. No application build was run online.

```sh
bundle='/Users/binemmanuel/.codex/tmp/natively-menu-candidate-20261105'
repo='/Users/binemmanuel/Projects/natively (antigravity)'
completion="$bundle/dependency-validation-20261105/collection-completion"
cd "$bundle"
shasum -a 256 -c SHA256SUMS
ruby dependency-validation-20261105/verify-prerequisite.rb
ruby snapshot.rb "$repo" "$completion/checkout-before.json"
```

The original continuation checksum set was also verified from `dependency-validation-20261105`. Source verification was repeated after tests/build. The new resolver is a copy of the previous disposable resolver restricted to exactly `androidx.collection:collection-jvm:1.4.2`, with transitive resolution disabled and Google Maven as the only repository. It does not edit application dependencies.

```sh
'/Users/binemmanuel/.gradle/wrapper/dists/gradle-9.3.1-all/9ot9r568e8zfvvd4mn8rbu1j0/gradle-9.3.1/bin/gradle' \
  --no-daemon --no-scan --console=plain --info \
  -p "$completion/resolver" resolveApproved
```

Outcome: exactly one JAR downloaded; required POM/module metadata already cached. Sources, checksums and output are retained. No broader resolution, graph changes, refresh, toolchain download or other online build occurred.

```sh
cd "$bundle/extraction_prerequisite/android"
./gradlew --offline --console=plain :app:testDebugUnitTest \
  --tests com.natively.android.NativeButtonIconMetricsTest \
  --tests com.natively.android.AppBarSubtreeTest \
  --tests com.natively.android.NativelyAndroidHostTest
cd "$bundle/extraction_prerequisite"
dart --packages="$bundle/prerequisite/.dart_tool/package_config.json" \
  "$bundle/prerequisite/packages/natively_cli/bin/natively.dart" \
  build apk --debug --no-pub --target lib/main.dart
```

Both pass. Existing `android/gradlew` always prepends `--offline`; normal CLI APK therefore also uses offline Gradle. Three resulting XML files were copied byte-for-byte to `test-results/`, parsed independently with Ruby REXML and hashed in `test-results.json`: 130 tests, zero failures/errors/skips.

```sh
cd "$bundle/extraction_prerequisite/android"
./gradlew --offline --console=plain -I "$completion/audit-original-graph.init.gradle" :app:auditOriginalGraphOffline
```

The disposable audit task is unchanged except for its new output path, preserving the prior audit. Ruby compared all four component lists with the pre-retrieval `original-graph-components.json`: exact match, zero missing external artifacts. `graph-comparison.json` records the counts and baseline hash. This does not add dependencies or affect application tasks.

```sh
cd "$completion"
mkdir -p dex
unzip -j "$bundle/extraction_prerequisite/build/app/outputs/flutter-apk/app-debug.apk" 'classes*.dex' -d dex
cp "$bundle/dex-metrics.rb" measure-dex.rb
ruby measure-dex.rb "$completion/dex"
```

The existing parser writes `dex-metrics.json` in this completion directory; historical metrics are not overwritten. Seven DEX files scanned; the method occurs once in `classes4.dex`: 11,245 16-bit code units / 87 registers. `dex-provenance.json` binds raw header, APK/hash/bytes, all DEX hashes, exact source/patch/graph and tool hash. APK/DEX binaries are disposable outputs, not proposed commit material.

```sh
cd "$bundle"
ruby reconstruct.rb "$repo" "$completion/reconstructed-candidate"
git -C "$bundle/dependency-validation-20261105/verified-prerequisite" apply --check --whitespace=error-all "$bundle/01-menu-source.patch"
ruby dependency-validation-20261105/verify-prerequisite.rb
ruby snapshot.rb "$repo" "$completion/checkout-after.json"
shasum -a 256 -c SHA256SUMS
cd "$bundle/dependency-validation-20261105"
shasum -a 256 -c SHA256SUMS
```

Fresh reconstruction verifies 4,912 candidate files/modes. Snapshot comparison verifies unchanged branch/HEAD/index and all 4,855 real-checkout paths during this continuation. The earlier concurrent AppBar source edit remains excluded. One initial checksum output redirection used a nonexistent relative directory; the command was rerun from the correct directory and passed. All older failure logs/reports remain intact.

No device tests, overlap reruns, new analysis/formatting of unchanged source, staging, commits or pushes were performed.

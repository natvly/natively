#!/usr/bin/env bash
set -euo pipefail

# Generated-app acceptance has two modes:
#   cold (default): isolate NATIVELY_HOME and provision the pinned runtime from
#                   scratch. This is the distribution/provisioning acceptance
#                   used by platform CI.
#   warm:           reuse the developer's existing verified managed runtime
#                   cache. No runtime repair/provisioning is attempted.
#
# Both modes still create a fresh generated application in an isolated temporary
# directory and validate that it does not reference the source checkout.
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat >&2 <<'EOF'
Usage: tool/accept_generated.sh android|ios [--cold|--warm]

  --cold  Provision the pinned managed runtime into an isolated empty cache.
          This is the default and is the mode used by distribution CI.

  --warm  Reuse the existing verified managed runtime cache. This avoids
          downloading/provisioning Flutter Zero again during local development.
          If the local managed runtime is missing or invalid, the command fails
          and asks you to run `natively runtime repair` explicitly.

Optional environment:
  NATIVELY_ACCEPTANCE_SURFACE=scroll
          Build the generated app with the Phase 11 ScrollAcceptanceSurface as
          its launch surface. This is a generated-project build acceptance; real
          physical scrolling remains covered by native acceptance tests.
EOF
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage
  exit 64
fi

target="$1"
case "$target" in
  android|ios) ;;
  *)
    usage
    exit 64
    ;;
esac

mode="cold"
if [[ $# -eq 2 ]]; then
  case "$2" in
    --cold) mode="cold" ;;
    --warm) mode="warm" ;;
    *)
      usage
      exit 64
      ;;
  esac
fi

acceptance_root="$(mktemp -d "${TMPDIR:-/tmp}/natively-distribution.XXXXXX")"
app="$acceptance_root/Natively Acceptance App"
# Use the candidate distribution, never the developer's activated release.
bash "$repo/tool/distribution/sdk.sh" "$acceptance_root/sdk"
cli="$acceptance_root/sdk/bin/natively"
fixtures="$repo/test/fixtures/native_acceptance"


# Distribution acceptance must not accidentally use Flutter SDK/runtime escape
# hatches. Warm mode differs only in whether NATIVELY_HOME points at a fresh or
# existing managed cache.
unset FLUTTER_ROOT NATIVELY_CACHE_DIR NATIVELY_LOCAL_FLUTTER_ZERO

if [[ "$mode" == "cold" ]]; then
  export NATIVELY_HOME="$acceptance_root/runtime home"
  "$cli" runtime repair
  "$cli" runtime verify
else
  export NATIVELY_HOME="${NATIVELY_HOME:-${HOME:-.}/.natively}"
  if ! "$cli" runtime verify; then
    cat >&2 <<EOF
Warm generated-app acceptance requires an existing verified managed runtime.
No runtime download or repair was attempted.

Provision/repair it once with:
  "$cli" runtime repair

Then rerun:
  ./tool/accept_generated.sh $target --warm
EOF
    exit 1
  fi
fi

"$cli" create "$app" --no-pub

# The always-run upload step needs the report path even if Gradle fails.
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "NATIVELY_ACCEPTANCE_APP=$app" >> "$GITHUB_ENV"
fi

# Only this disposable test application sees unpublished candidate packages.
# Keep overrides out of the generated pubspec and SDK archive.
test ! -e "$app/natively_sdk"
test -f "$app/.natively-host"
dart "$repo/tool/distribution/stage.dart" "$acceptance_root/packages" > "$acceptance_root/order"
{
  echo 'dependency_overrides:'
  while IFS= read -r package; do
    printf '  %s:\n    path: ../packages/%s\n' "$package" "$package"
  done < "$acceptance_root/order"
} > "$app/pubspec_overrides.yaml"

cp "$fixtures/dart/"*.dart "$app/lib/"
if [[ "$target" == ios ]]; then
  cp "$fixtures/RunnerTests.swift" "$app/ios/RunnerTests/"
else
  tests="$app/android/app/src/androidTest/kotlin/com/natively/android"
  mkdir -p "$tests"
  sed 's/com\.natively\.counter/com.example.nativelyacceptanceapp/g' \
    "$fixtures/CounterAcceptanceTest.kt" > "$tests/CounterAcceptanceTest.kt"
  cp -R "$fixtures/test" "$app/android/app/src/test"
  cat "$fixtures/gradle.kts" >> "$app/android/app/build.gradle.kts"
fi

acceptance_surface="${NATIVELY_ACCEPTANCE_SURFACE:-default}"
case "$acceptance_surface" in
  default) ;;
  scroll)
    cat > "$app/lib/main.dart" <<'DART'
import 'package:natively/natively.dart';

import 'scroll_surface.dart';

void main() {
  runApp(const ScrollAcceptanceSurface());
}
DART
    ;;
  *)
    echo "Unsupported NATIVELY_ACCEPTANCE_SURFACE: $acceptance_surface" >&2
    exit 64
    ;;
esac

cd "$app"
"$cli" pub get
"$cli" runtime info

if grep -F -q -- "$repo" pubspec.yaml pubspec_overrides.yaml; then
  echo 'Generated dependencies reference the source checkout.' >&2
  exit 1
fi

if [[ "$target" == "android" ]]; then
  "$cli" build apk --debug
  bash "$fixtures/robolectric-sdks.sh" "$app/android/robolectric"
  (cd android && ./gradlew testDebugUnitTest assembleDebugAndroidTest --no-daemon)
  "$cli" build apk --release
else
  "$cli" build ios --debug --simulator
fi

if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "NATIVELY_ACCEPTANCE_CLI=$cli" >> "$GITHUB_ENV"
  echo "NATIVELY_HOME=$NATIVELY_HOME" >> "$GITHUB_ENV"
fi

printf 'Generated acceptance mode: %s\nGenerated acceptance surface: %s\nGenerated project: %s\nManaged cache: %s\n' \
  "$mode" "$acceptance_surface" "$app" "$NATIVELY_HOME"

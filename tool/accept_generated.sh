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
cli="$repo/bin/natively"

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

"$cli" create "$app"

acceptance_surface="${NATIVELY_ACCEPTANCE_SURFACE:-default}"
case "$acceptance_surface" in
  default) ;;
  scroll)
    generated_main="$app/lib/main.dart"
    if ! grep -F -q 'runApp(const CounterApp());' "$generated_main"; then
      echo 'Generated Counter entry point did not match the expected canonical form.' >&2
      exit 1
    fi
    generated_main_tmp="$generated_main.tmp"
    sed 's/runApp(const CounterApp());/runApp(const CounterApp(showScrollSurface: true));/' \
      "$generated_main" > "$generated_main_tmp"
    mv "$generated_main_tmp" "$generated_main"
    ;;
  *)
    echo "Unsupported NATIVELY_ACCEPTANCE_SURFACE: $acceptance_surface" >&2
    exit 64
    ;;
esac

# Make test reports available to the upload step even when Gradle fails.
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "NATIVELY_ACCEPTANCE_APP=$app" >> "$GITHUB_ENV"
  echo "NATIVELY_HOME=$NATIVELY_HOME" >> "$GITHUB_ENV"
fi

cd "$app"
"$cli" pub get
"$cli" runtime info

source_checkout_reference=0
while IFS= read -r generated_pubspec; do
  if grep -F -q -- "$repo" "$generated_pubspec"; then
    printf 'Generated source-checkout reference: %s\n' "$generated_pubspec" >&2
    source_checkout_reference=1
  fi
done < <(find pubspec.yaml natively_sdk -type f -name pubspec.yaml -print 2>/dev/null)

if [[ "$source_checkout_reference" -ne 0 ]]; then
  echo 'Generated dependencies reference the source checkout.' >&2
  exit 1
fi

if [[ "$target" == "android" ]]; then
  "$cli" build apk --debug
  (cd android && ./gradlew testDebugUnitTest assembleDebugAndroidTest --no-daemon)
  "$cli" build apk --release
else
  "$cli" build ios --debug --simulator
fi

printf 'Generated acceptance mode: %s\nGenerated acceptance surface: %s\nGenerated project: %s\nManaged cache: %s\n' \
  "$mode" "$acceptance_surface" "$app" "$NATIVELY_HOME"

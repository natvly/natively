#!/usr/bin/env bash
set -euo pipefail

# Distribution build acceptance uses only the Natively CLI and an isolated cold cache.
# Platform CI performs a separate generated-app launch smoke after native tests.
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="${1:?Usage: tool/accept_generated.sh android|ios}"
case "$target" in android|ios) ;; *) exit 64 ;; esac
acceptance_root="$(mktemp -d "${TMPDIR:-/tmp}/natively-distribution.XXXXXX")"
export NATIVELY_HOME="$acceptance_root/runtime home"
unset FLUTTER_ROOT NATIVELY_CACHE_DIR NATIVELY_LOCAL_FLUTTER_ZERO
app="$acceptance_root/Natively Acceptance App"
cli="$repo/bin/natively"

"$cli" runtime repair
"$cli" runtime verify
"$cli" create "$app"
cd "$app"
"$cli" pub get
"$cli" runtime info
if rg --fixed-strings "$repo" pubspec.yaml natively_sdk --glob pubspec.yaml; then
  echo 'Generated dependencies reference the source checkout.' >&2
  exit 1
fi
if [[ "$target" == android ]]; then
  "$cli" build apk --debug
  (cd android && ./gradlew testDebugUnitTest assembleDebugAndroidTest --no-daemon)
else
  "$cli" build ios --debug --simulator
fi
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "NATIVELY_ACCEPTANCE_APP=$app" >> "$GITHUB_ENV"
  echo "NATIVELY_HOME=$NATIVELY_HOME" >> "$GITHUB_ENV"
fi
printf 'Generated project: %s\nManaged cache: %s\n' "$app" "$NATIVELY_HOME"

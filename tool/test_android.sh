#!/usr/bin/env bash
set -euo pipefail

# Android verification needs a real device; the platform-neutral gate remains verify.sh.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
export FLUTTER_STORAGE_BASE_URL="${FLUTTER_STORAGE_BASE_URL:-https://engine.flutter0.dev}"

ANDROID_TEST_ADB="$(command -v adb || true)"
if [[ -z "$ANDROID_TEST_ADB" ]]; then
  for sdk_dir in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
    if [[ -n "$sdk_dir" && -x "$sdk_dir/platform-tools/adb" ]]; then
      ANDROID_TEST_ADB="$sdk_dir/platform-tools/adb"
      break
    fi
  done
fi
if [[ -z "$ANDROID_TEST_ADB" ]]; then
  echo "Android platform-tools not found. Add adb to PATH or set ANDROID_HOME." >&2
  exit 1
fi

devices="$("$ANDROID_TEST_ADB" devices)"
printf '%s\n' "$devices"
if ! awk -v serial="${ANDROID_SERIAL:-}" '
  $2 == "device" && (serial == "" || $1 == serial) { found = 1 }
  END { exit !found }
' <<< "$devices"; then
  echo "Start an Android emulator or connect and authorize a device, then rerun this script." >&2
  exit 1
fi

: "${NATIVELY_ACCEPTANCE_APP:?Run tool/accept_generated.sh android first and set NATIVELY_ACCEPTANCE_APP to the generated project}"
cd "$NATIVELY_ACCEPTANCE_APP/android"
echo "Reports: $NATIVELY_ACCEPTANCE_APP/build/app/reports/"
exec ./gradlew testDebugUnitTest connectedDebugAndroidTest --no-daemon "$@"

#!/usr/bin/env bash
set -euo pipefail

# Keep both acceptance commands in one shell: emulator-runner executes each
# script input line in a separate sh process.
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${NATIVELY_ACCEPTANCE_APP:?Run tool/accept_generated.sh android first}"
: "${ANDROID_SERIAL:?Set ANDROID_SERIAL to the acceptance emulator}"
results="${RUNNER_TEMP:-$NATIVELY_ACCEPTANCE_APP/build}"
trap 'adb -s "$ANDROID_SERIAL" logcat -d > "$results/android-acceptance-logcat.txt"' EXIT

adb -s "$ANDROID_SERIAL" shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural
adb -s "$ANDROID_SERIAL" shell settings put global enable_back_animation 1
cd "$NATIVELY_ACCEPTANCE_APP/android"
./gradlew connectedDebugAndroidTest --no-daemon
dart "$repo/tool/smoke_launch_generated.dart" \
  --app "$NATIVELY_ACCEPTANCE_APP" --cli "$repo/bin/natively" --device "$ANDROID_SERIAL"

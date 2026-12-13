#!/usr/bin/env bash
set -euo pipefail

# Keep the acceptance commands in one shell: emulator-runner executes each
# script input line in a separate sh process.
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${NATIVELY_ACCEPTANCE_APP:?Run tool/accept_generated.sh android first}"
: "${ANDROID_SERIAL:?Set ANDROID_SERIAL to the acceptance emulator}"
results="${RUNNER_TEMP:-$NATIVELY_ACCEPTANCE_APP/build}"
mkdir -p "$results"
outcome=BLOCKED
phase="emulator readiness"
report() {
  local status=$?
  trap - EXIT
  adb -s "$ANDROID_SERIAL" logcat -d > "$results/android-acceptance-logcat.txt" || true
  adb -s "$ANDROID_SERIAL" shell dumpsys window > "$results/android-acceptance-window.txt" || true
  adb -s "$ANDROID_SERIAL" shell dumpsys activity > "$results/android-acceptance-activity.txt" || true
  dart "$repo/tool/evidence/android_support.dart" report "$results" "$outcome" "$phase" "$status"
  exit "$status"
}
trap report EXIT

# sys.boot_completed does not mean boot broadcasts and SystemUI are idle.
# Do not compete with first-boot work by starting Gradle immediately.
dart "$repo/tool/evidence/android_support.dart" idle "$ANDROID_SERIAL"
adb -s "$ANDROID_SERIAL" shell dumpsys window > "$results/android-acceptance-window.txt"
if grep -Eq 'mCurrentFocus=.*(Application Not Responding|Application Error)' "$results/android-acceptance-window.txt"; then
  echo "BLOCKED: a system error dialog owns input focus. Inspect emulator logcat and window artifacts." >&2
  exit 78
fi

adb -s "$ANDROID_SERIAL" shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural
adb -s "$ANDROID_SERIAL" shell settings put global enable_back_animation 1
# The environment fixture toggles animator duration and restores its initial
# value. Give the disposable CI emulator a concrete value to restore, even
# when a fresh image has no settings row for the system default.
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
  adb -s "$ANDROID_SERIAL" shell settings put global animator_duration_scale 1
  scale=$(adb -s "$ANDROID_SERIAL" shell settings get global animator_duration_scale)
  echo "Initial emulator animator_duration_scale=$scale"
  [[ "$scale" == 1 ]]
fi
outcome=FAIL
phase=connectedDebugAndroidTest
# Isolated application flows; see tool/src/android_acceptance_selection.dart.
(cd "$repo" && dart run tool/test_generated_android.dart \
  --app "$NATIVELY_ACCEPTANCE_APP" --results "$results")
phase=smoke_launch_generated.dart
dart "$repo/tool/smoke_launch_generated.dart" \
  --app "$NATIVELY_ACCEPTANCE_APP" --cli "${NATIVELY_ACCEPTANCE_CLI:-$(dirname "$NATIVELY_ACCEPTANCE_APP")/sdk/bin/natively}" --device "$ANDROID_SERIAL"

phase=android_release_launch
expected_text='Count: 0'
if [[ "${NATIVELY_ACCEPTANCE_SURFACE:-default}" == scroll ]]; then
  expected_text='Tapped count: 0'
fi
dart "$repo/tool/smoke_launch_generated.dart" \
  --android-release-apk "$NATIVELY_ACCEPTANCE_APP/build/app/outputs/flutter-apk/app-release.apk" \
  --device "$ANDROID_SERIAL" --activity com.example.nativelyacceptanceapp/.MainActivity \
  --expect-text "$expected_text"
outcome=PASS

#!/usr/bin/env bash
set -euo pipefail

# Keep both acceptance commands in one shell: emulator-runner executes each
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
  python3 - "$results" "$outcome" "$phase" "$status" "$NATIVELY_ACCEPTANCE_APP" <<'PY'
import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

directory, status, phase, exit_code, app = sys.argv[1:]
result = {"status": status, "phase": phase, "exit": int(exit_code)}
reports = list(Path(app).glob("build/app/outputs/androidTest-results/connected/debug/TEST-*.xml"))
if reports and phase != "emulator readiness":
    counts = {"tests": 0, "failures": 0, "errors": 0, "skipped": 0}
    for report in reports:
        suite = ET.parse(report).getroot()
        for key in counts:
            counts[key] += int(suite.get(key, 0))
    result.update(passed=counts["tests"] - counts["failures"] - counts["errors"] - counts["skipped"],
                  failed=counts["failures"] + counts["errors"], skipped=counts["skipped"])
(Path(directory) / "android-acceptance-outcome.json").write_text(json.dumps(result, indent=2) + "\n")
print(result)
PY
  exit "$status"
}
trap report EXIT

# sys.boot_completed does not mean boot broadcasts and SystemUI are idle.
# Do not compete with first-boot work by starting Gradle immediately.
python3 - "$ANDROID_SERIAL" <<'PY'
import subprocess
import sys

try:
    result = subprocess.run(
        ["adb", "-s", sys.argv[1], "shell", "am", "wait-for-broadcast-idle"],
        capture_output=True, text=True, timeout=120, check=True,
    )
    if "All broadcast queues are idle!" not in result.stdout:
        raise RuntimeError(result.stdout + result.stderr)
    print(result.stdout)
except (subprocess.SubprocessError, RuntimeError) as error:
    raise SystemExit(f"BLOCKED: emulator boot broadcasts did not become idle: {error}")
PY
adb -s "$ANDROID_SERIAL" shell dumpsys window > "$results/android-acceptance-window.txt"
if grep -Eq 'mCurrentFocus=.*(Application Not Responding|Application Error)' "$results/android-acceptance-window.txt"; then
  echo "BLOCKED: a system error dialog owns input focus. Inspect emulator logcat and window artifacts." >&2
  exit 78
fi

adb -s "$ANDROID_SERIAL" shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural
adb -s "$ANDROID_SERIAL" shell settings put global enable_back_animation 1
cd "$NATIVELY_ACCEPTANCE_APP/android"
outcome=FAIL
phase=connectedDebugAndroidTest
# Leave CPU and memory for SystemUI on the two-CPU, 8 GB private runner.
./gradlew connectedDebugAndroidTest --no-daemon --max-workers=1 \
  '-Dorg.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=256m -XX:+HeapDumpOnOutOfMemoryError'
phase=smoke_launch_generated.dart
dart "$repo/tool/smoke_launch_generated.dart" \
  --app "$NATIVELY_ACCEPTANCE_APP" --cli "$repo/bin/natively" --device "$ANDROID_SERIAL"
outcome=PASS

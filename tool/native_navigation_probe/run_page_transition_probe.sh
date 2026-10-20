#!/usr/bin/env bash
# Disposable page-transition probe runner. Records each variant's real
# gesture run and copies logs, screenshots and recordings into OUT.
#
#   tool/native_navigation_probe/run_page_transition_probe.sh SERIAL OUT [variant...]
set -euo pipefail

serial=$1
out=$2
shift 2
variants=("${@:-legacy aosp sharedAxis sharedAxisTuned slideFade}")
read -r -a variants <<<"${variants[*]}"

adb=${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb
apks=tool/native_navigation_probe/android/build/outputs/apk
a() { "$adb" -s "$serial" "$@"; }

sdk=$(a shell getprop ro.build.version.sdk | tr -d '\r')
model=$(a shell getprop ro.product.model | tr -d '\r ')
mode=$(a shell settings get secure navigation_mode | tr -d '\r')
dest="$out/api${sdk}-${model}"
mkdir -p "$dest"
echo "device=$model sdk=$sdk navigation_mode=$mode (2 = gesture)" | tee "$dest/device.txt"

a install -r -t "$apks/debug/native-navigation-capability-probe-debug.apk" >/dev/null
a install -r -t "$apks/androidTest/debug/native-navigation-capability-probe-debug-androidTest.apk" >/dev/null
files=/sdcard/Android/data/com.natively.probe/files

for variant in "${variants[@]}"; do
  a shell rm -f "$files/$variant-*.png" "/sdcard/$variant.mp4"
  a logcat -c
  a shell screenrecord --bit-rate 8000000 "/sdcard/$variant.mp4" &
  recorder=$!
  sleep 1
  set +e
  a shell am instrument -w -r \
    -e class "com.natively.probe.PageTransitionTest#$variant" \
    com.natively.probe.test/androidx.test.runner.AndroidJUnitRunner >"$dest/$variant-instrument.txt" 2>&1
  set -e
  sleep 1
  a shell pkill -INT screenrecord || true
  wait "$recorder" || true
  sleep 1
  a logcat -d -s PAGE_TRANSITION_PROBE:I >"$dest/$variant-samples.log"
  a pull "/sdcard/$variant.mp4" "$dest/$variant.mp4" >/dev/null || true
  for shot in $(a shell ls "$files" 2>/dev/null | tr -d '\r' | grep "^$variant-" || true); do
    a pull "$files/$shot" "$dest/$shot" >/dev/null
  done
  if grep -q 'OK (1 test)' "$dest/$variant-instrument.txt"; then status=PASS; else status=FAIL; fi
  echo "$variant: $status" | tee -a "$dest/summary.txt"
done

#!/bin/sh
# External acceptance handshake only; operates the explicitly approved simulator.
set -eu
progress_simulator_id=${1:?Pass an existing approved simulator ID}
case "$progress_simulator_id" in
  21D1D23A-4F67-45D6-8002-4522F9BC3403|394B2939-328F-412D-9199-74C45E9164E6) ;;
  *) echo 'This evidence driver accepts only the recorded existing simulators.' >&2; exit 1 ;;
esac
trap 'xcrun simctl ui "$progress_simulator_id" appearance light' EXIT
for progress_style in dark light; do
  progress_request=/tmp/progress-options-appearance-$progress_style
  progress_waits=0
  until [ -f "$progress_request" ]; do
    progress_waits=$((progress_waits + 1))
    [ "$progress_waits" -lt 900 ] || exit 1
    sleep 0.2
  done
  xcrun simctl ui "$progress_simulator_id" appearance "$progress_style"
  printf '%s\n' "$progress_style" > "$progress_request-done"
  printf 'Applied actual simulator appearance %s\n' "$progress_style"
done

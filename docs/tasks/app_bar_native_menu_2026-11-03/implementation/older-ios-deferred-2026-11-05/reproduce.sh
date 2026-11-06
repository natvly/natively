#!/bin/bash
set -euo pipefail

# Independent native probe only. Supply an existing, currently authorized simulator.
if [[ $# -ne 3 ]]; then
  echo "Usage: bash reproduce.sh EXISTING_SIMULATOR_ID NEW_EXTERNAL_OUTPUT_DIR diagnostic|input" >&2
  exit 2
fi

task_device="$1"
task_output="$2"
task_mode="$3"
task_source="$(cd "$(dirname "$0")" && pwd)"

case "$task_output" in
  /*) ;;
  *) echo 'Output directory must be absolute and outside the checkout.' >&2; exit 2 ;;
esac

task_output="$(ruby -e 'puts File.expand_path(ARGV.fetch(0))' "$task_output")"
task_checkout="$(git -C "$task_source" rev-parse --show-toplevel)"
case "$task_output/" in
  "$task_checkout/"*) echo 'Probe output must be outside the checkout.' >&2; exit 2 ;;
esac

if [[ -e "$task_output" ]]; then
  echo 'Output directory already exists; refusing to overwrite evidence.' >&2
  exit 2
fi

case "$task_mode" in
  diagnostic) task_tests='ControlTests-disabled-ax-diagnostic.swift.txt' ;;
  input) task_tests='ControlTests.swift.txt' ;;
  *) echo 'Choose diagnostic or input.' >&2; exit 2 ;;
esac

mkdir -p "$task_output/Control.xcodeproj/xcshareddata/xcschemes"
cp "$task_source/probe/AppDelegate.swift.txt" "$task_output/AppDelegate.swift"
cp "$task_source/probe/$task_tests" "$task_output/ControlTests.swift"
cp "$task_source/probe/project.pbxproj.txt" "$task_output/Control.xcodeproj/project.pbxproj"
cp "$task_source/probe/Control.xcscheme.txt" "$task_output/Control.xcodeproj/xcshareddata/xcschemes/Control.xcscheme"

task_selection=()
if [[ "$task_mode" == input ]]; then
  task_selection=(-only-testing:ControlTests/ControlTests/testDeferredImmediate)
fi

xcodebuild -project "$task_output/Control.xcodeproj" -scheme Control \
  -destination "platform=iOS Simulator,id=$task_device" \
  -derivedDataPath "$task_output/build" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  test "${task_selection[@]}" -resultBundlePath "$task_output/result.xcresult" \
  > "$task_output/test.log" 2>&1

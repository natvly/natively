#!/bin/bash
set -euo pipefail
# Does not acquire runtimes, create/clone/boot simulators, change settings or sign.
# Running on a named existing device still requires the owner's authorization.
if [[ $# -lt 2 ]]; then
  echo 'Usage: reproduce.sh build NEW_EXTERNAL_DIR | run NEW_EXTERNAL_DIR EXISTING_BOOTED_UDID TEST_METHOD' >&2
  exit 2
fi
task_action="$1"
task_output="$2"
task_source="$(cd "$(dirname "$0")" && pwd)"
case "$task_output" in /*) ;; *) echo 'Absolute output path required' >&2; exit 2;; esac
task_checkout="$(git -C "$task_source" rev-parse --show-toplevel)"
task_output="$(ruby -e 'puts File.expand_path(ARGV.fetch(0))' "$task_output")"
case "$task_output/" in "$task_checkout/"*) echo 'Output must be external to checkout' >&2; exit 2;; esac
[[ ! -e "$task_output" ]] || { echo 'Refusing to overwrite existing evidence' >&2; exit 2; }
case "$task_action" in
  build) [[ $# -eq 2 ]] || exit 2 ;;
  run)
    [[ $# -eq 4 ]] || exit 2
    task_device="$3"
    task_method="$4"
    # Validate before writing files or invoking test tooling. Modern targets fail.
    ruby -rjson -ropen3 -rrubygems -e '
      output, error, status = Open3.capture3("xcrun", "simctl", "list", "--json")
      abort(error) unless status.success?
      inventory = JSON.parse(output)
      pair = inventory.fetch("devices").flat_map { |r,ds| ds.map { |d| [r,d] } }.find { |r,d| d["udid"] == ARGV.fetch(0) }
      abort("Named existing simulator not found") unless pair
      runtime = inventory.fetch("runtimes").find { |r| r["identifier"] == pair[0] }
      abort("Runtime unavailable") unless runtime && runtime["isAvailable"] && pair[1]["isAvailable"]
      version = Gem::Version.new(runtime.fetch("version"))
      abort("Actual iOS16–17.3 required; modern substitute refused") unless version >= Gem::Version.new("16.0") && version < Gem::Version.new("17.4")
      abort("Target must already be booted and separately authorized, unoccupied") unless pair[1]["state"] == "Booted"
      puts JSON.pretty_generate({runtime:runtime.slice("name","version","buildversion"),device:pair[1].slice("name","udid","state")})
    ' "$task_device"
    case "$task_method" in
      testDirectRootGate|testAutomaticRootComparison|testDeclineAndLaterExplicitOpen|testDisabledTriggers|testDisabledAccessibilityComparison|testMatchedSlotsAndLiveContent|testUpdatesCloseAndRemovalDuringNativePresentation|testRowDisabledWhileSnapshotOpen) ;;
      *) echo 'Unknown bounded test method' >&2; exit 2;;
    esac
    ;;
  *) exit 2;;
esac
mkdir -p "$task_output/Control.xcodeproj/xcshareddata/xcschemes"
cp "$task_source/probe/AppDelegate.swift.txt" "$task_output/AppDelegate.swift"
cp "$task_source/probe/ControlTests.swift.txt" "$task_output/ControlTests.swift"
cp "$task_source/probe/project.pbxproj.txt" "$task_output/Control.xcodeproj/project.pbxproj"
cp "$task_source/probe/Control.xcscheme.txt" "$task_output/Control.xcodeproj/xcshareddata/xcschemes/Control.xcscheme"
xcodebuild -version > "$task_output/xcode-version.txt"
xcodebuild -showsdks > "$task_output/sdks.txt"
xcrun simctl list --json > "$task_output/inventory.json"
if [[ "$task_action" == build ]]; then
  task_destination='generic/platform=iOS Simulator'
  task_operation='build-for-testing'
  task_arguments=(build-for-testing)
else
  task_destination="platform=iOS Simulator,id=$task_device"
  task_operation='test'
  task_arguments=(test "-only-testing:ControlTests/ControlTests/$task_method")
fi
printf '%s\n' "$task_operation" "$task_destination" "${task_arguments[@]}" > "$task_output/selection.txt"
# No parallel test runners, automatic destination selection or provisioning.
task_command=(xcodebuild -project "$task_output/Control.xcodeproj" -scheme Control
  -destination "$task_destination" -derivedDataPath "$task_output/build"
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1
  "${task_arguments[@]}" -resultBundlePath "$task_output/result.xcresult"
  CODE_SIGNING_ALLOWED=NO)
printf '%q ' "${task_command[@]}" > "$task_output/command.sh.txt"
printf '\n' >> "$task_output/command.sh.txt"
if "${task_command[@]}" > "$task_output/xcodebuild.log" 2>&1; then
  task_status=0
else
  task_status=$?
fi
if [[ "$task_action" == run ]]; then
  if task_container="$(xcrun simctl get_app_container "$task_device" com.natively.probe.p1older data 2> "$task_output/container-error.txt")"; then
    if [[ -f "$task_container/Documents/trace.txt" ]]; then
      cp "$task_container/Documents/trace.txt" "$task_output/native-trace.txt"
    fi
  fi
fi
printf '%s\n' "$task_status" > "$task_output/exit-status.txt"
exit "$task_status"

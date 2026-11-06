#!/bin/sh
set -eu

# The caller supplies an already approved, available simulator. No device creation.
if [ "$#" -ne 1 ]; then
  echo "Usage: sh reproduce.sh EXISTING_APPROVED_SIMULATOR_UDID" >&2
  exit 2
fi

probe_source=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repository=$(git -C "$probe_source" rev-parse --show-toplevel)
probe_output=$(mktemp -d /tmp/natively-direct-toolbar-reproduction.XXXXXX)

cp "$probe_source/AppDelegate.swift" "$probe_output/AppDelegate.swift"
cp "$probe_source/ControlTests.swift" "$probe_output/ControlTests.swift"
cp -R "$probe_source/Control.xcodeproj" "$probe_output/Control.xcodeproj"
cp "$repository/examples/counter/assets/smile-gb3f5a94c1_1280.jpg" "$probe_output/avatar.jpg"

echo "Disposable probe: $probe_output"
xcodebuild -project "$probe_output/Control.xcodeproj" -scheme Control \
  -destination "platform=iOS Simulator,id=$1" \
  -parallel-testing-enabled NO \
  -derivedDataPath "$probe_output/build" \
  -resultBundlePath "$probe_output/result.xcresult" \
  test > "$probe_output/build-and-test.log" 2>&1

xcrun xcresulttool export attachments --path "$probe_output/result.xcresult" \
  --output-path "$probe_output/attachments"
echo "Results and attachments retained in $probe_output"

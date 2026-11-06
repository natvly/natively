#!/bin/sh
set -eu

# Uses an already booted approved simulator only; never boots or creates devices.
device=${1:?Pass an existing approved booted simulator UDID}
language=${2:-en}
output=${3:?Pass an output directory outside the repository}
case "$device" in
  21D1D23A-4F67-45D6-8002-4522F9BC3403|394B2939-328F-412D-9199-74C45E9164E6) ;;
  *) echo 'This probe is limited to the two recorded approved devices.' >&2; exit 1 ;;
esac
case "$language" in en|ar) ;; *) echo 'Use en or ar.' >&2; exit 1 ;; esac
xcrun simctl list devices booted | rg -q "$device.*Booted"

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
build_dir=$(mktemp -d /tmp/natively-checkmark-bubble.XXXXXX)
trap 'rm -rf "$build_dir"' EXIT
mkdir -p "$build_dir/Probe.app" "$output"
cp "$source_dir/Info.plist" "$build_dir/Probe.app/Info.plist"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
xcrun swiftc -parse-as-library -module-name Probe -sdk "$sdk" \
  -target arm64-apple-ios17.0-simulator "$source_dir/Probe.swift" \
  -o "$build_dir/Probe.app/Probe"
codesign --force --sign - "$build_dir/Probe.app"
bundle=org.natively.checkmark-bubble-probe
xcrun simctl terminate "$device" "$bundle" 2>/dev/null || true
xcrun simctl install "$device" "$build_dir/Probe.app"
container=$(xcrun simctl get_app_container "$device" "$bundle" data)
rm -f "$container/Documents/probe.json"
xcrun simctl launch "$device" "$bundle" \
  -AppleLanguages "($language)" -AppleLocale "$language"
attempt=0
until test -f "$container/Documents/probe.json"; do
  attempt=$((attempt + 1))
  test "$attempt" -lt 20 || { echo 'Probe report timed out.' >&2; exit 1; }
  sleep 1
done
cp "$container/Documents/probe.json" "$output/probe.json"
xcrun simctl io "$device" screenshot "$output/screen.png"
dart run "$source_dir/verify_probe.dart" "$output/probe.json"

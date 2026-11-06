#!/bin/sh
set -eu
device=${1:?Pass an existing approved booted simulator UUID}
language=${2:-en}
output=${3:?Pass an output directory outside the repository}
case "$device" in
  21D1D23A-4F67-45D6-8002-4522F9BC3403|394B2939-328F-412D-9199-74C45E9164E6) ;;
  *) echo 'Only the two recorded approved devices are admitted.' >&2; exit 1 ;;
esac
case "$language" in en|ar) ;; *) exit 1 ;; esac
xcrun simctl list devices booted | rg -q "$device.*Booted"
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$source_dir/../../.." && pwd)
build_dir=$(mktemp -d /tmp/natively-sf-catalogue.XXXXXX)
trap 'rm -rf "$build_dir"' EXIT
mkdir -p "$build_dir/Probe.app" "$output"
cp "$source_dir/Info.plist" "$build_dir/Probe.app/Info.plist"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
if test -n "${4:-}"; then
  cp -R "$4/." "$build_dir/Probe.app/"
  cp "$(dirname -- "$4")/source-manifest.sha256" "$output/source-manifest.sha256"
else
  mkdir -p "$build_dir/sources"
  cp "$repo"/native/ios/Sources/NativelyIos/*.swift "$build_dir/sources/"
  cp "$source_dir/NativeProbe.swift" "$build_dir/sources/"
  shasum -a 256 "$build_dir"/sources/*.swift \
    "$source_dir/Info.plist" | sed "s|$build_dir/sources/|native-source-snapshot/|g" \
    > "$output/source-manifest.sha256"
  xcrun swiftc -parse-as-library -module-name Probe -sdk "$sdk" \
    -target arm64-apple-ios17.0-simulator \
    "$build_dir"/sources/*.swift \
    -o "$build_dir/Probe.app/Probe"
  codesign --force --sign - "$build_dir/Probe.app"
  cp -R "$build_dir/Probe.app" "$output/Probe.app"
fi
shasum -a 256 "$build_dir/Probe.app/Probe" | sed "s|$build_dir/Probe.app/|Probe.app/|" \
  > "$output/binary.sha256"
bundle=org.natively.sf-catalogue-probe
xcrun simctl terminate "$device" "$bundle" 2>/dev/null || true
xcrun simctl install "$device" "$build_dir/Probe.app"
container=$(xcrun simctl get_app_container "$device" "$bundle" data)
rm -f "$container/Documents/probe.json"
xcrun simctl launch "$device" "$bundle" -AppleLanguages "($language)" -AppleLocale "$language"
attempt=0
until test -f "$container/Documents/probe.json"; do
  attempt=$((attempt + 1))
  test "$attempt" -lt 60 || { echo 'Probe timed out.' >&2; exit 1; }
  sleep 1
done
cp "$container/Documents/probe.json" "$output/probe.json"
xcrun simctl io "$device" screenshot "$output/screen.png"
dart run "$source_dir/verify_probe.dart" "$output/probe.json"

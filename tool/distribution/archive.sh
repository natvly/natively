#!/bin/bash
# Produce release assets outside the source checkout.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:?Specify a new absolute output directory}
[[ "$out" = /* && -f LICENSE && -f NOTICE ]]
[[ $# -eq 1 || ( $# -eq 2 && "$2" == --windows-zip ) ]]
mkdir "$out"
if [[ ${2:-} == --windows-zip ]]; then
  # The same Dart bootstrap selects the Windows SDK and its checksum.
  bash tool/distribution/sdk.sh "$out/sdk" --windows-launcher
  (cd "$out/sdk" && zip -qr "$out/natively-sdk-windows.zip" .)
  (cd "$out" && shasum -a 256 natively-sdk-windows.zip > natively-sdk-windows.zip.sha256)
  cp "$out/sdk/packages/natively_cli/bin/install.dart" "$out/install.dart"
  exit 0
fi
bash tool/distribution/sdk.sh "$out/sdk"
cp "$out/sdk/packages/natively_cli/bin/install.dart" "$out/install.dart"
cd "$out"
COPYFILE_DISABLE=1 tar -czf natively-sdk.tar.gz -C sdk .
shasum -a 256 natively-sdk.tar.gz > natively-sdk.tar.gz.sha256

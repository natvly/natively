#!/bin/bash
# Produce the three release assets outside the source checkout.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:?Specify a new absolute output directory}
[[ "$out" = /* && -f LICENSE && -f NOTICE ]]
mkdir "$out"
bash tool/distribution/sdk.sh "$out/sdk"
cp "$out/sdk/packages/natively_cli/bin/install.dart" "$out/install.dart"
cd "$out"
COPYFILE_DISABLE=1 tar -czf natively-sdk.tar.gz -C sdk .
shasum -a 256 natively-sdk.tar.gz > natively-sdk.tar.gz.sha256

#!/usr/bin/env bash
set -euo pipefail

# Robolectric's runtime resolver bypasses Gradle. Stage its exact 4.14.1
# preinstrumented SDKs (API 24, 27, 28, 34 and the API 35 resources jar)
# before starting the worker. Never retry a test or trust an unverified jar.
destination=${1:?Expected a disposable SDK directory}
mkdir -p "$destination"
cache="${NATIVELY_ROBOLECTRIC_CACHE:-}"
if [[ -n "$cache" ]]; then mkdir -p "$cache"; fi
partial="$(mktemp "$destination/.download.XXXXXX")"
trap 'rm -f "$partial"' EXIT

verify() {
  local digest
  digest="$(shasum -a 256 "$1")" || return 1
  [[ "${digest%% *}" == "$2" ]]
}

fetch() {
  local artifact="$1" repository
  # Try the Central mirror and the canonical endpoint once each. A test
  # failure or a checksum mismatch must never trigger another attempt.
  for repository in https://maven-central.storage-download.googleapis.com/maven2 \
                    https://repo.maven.apache.org/maven2; do
    echo "Fetching ${artifact##*/} from $repository"
    if curl --fail --silent --show-error --connect-timeout 15 --max-time 180 \
        --output "$partial" "$repository/$artifact"; then
      return 0
    fi
  done
  return 1
}

while read -r version sha256; do
  jar="android-all-instrumented-$version.jar"
  artifact="org/robolectric/android-all-instrumented/$version/$jar"
  local_jar="$HOME/.m2/repository/$artifact"
  if [[ -n "$cache" ]]; then local_jar="$cache/$jar"; fi

  if [[ -f "$local_jar" ]] && verify "$local_jar" "$sha256"; then
    cp "$local_jar" "$destination/$jar"
    continue
  fi

  fetch "$artifact"

  if ! verify "$partial" "$sha256"; then
    echo "Missing or invalid Robolectric SDK: $jar (expected SHA-256 $sha256)" >&2
    exit 1
  fi
  cp "$partial" "$destination/$jar"
  if [[ -n "$cache" ]]; then cp "$partial" "$cache/$jar"; fi
done <<'SDKS'
7.0.0_r1-robolectric-r1-i7 57dc8d57a5d69adacf3aa4306aefbf147bd1621da347e20f3cf1f41c88a5dd49
8.1.0-robolectric-4611349-i7 9aa87154e4b464edd7bd4f7f8870402599a2d90c14c660ed6907d42c7410e05f
9-robolectric-4913185-2-i7 dbb1c88987b54cef3132695a1b4d2f4851ba06286a6fa7d15772f98fd1f0cdf7
14-robolectric-10818077-i7 3fdac2d463f431c6b8d83b9d0ca739e795de75fffedee648c6761bd4bd864701
15-robolectric-12650502-i7 33c2d7cc4186d4605269d5d411fa1818972c5b30a9f70bfbbd3d430b076af52f
SDKS

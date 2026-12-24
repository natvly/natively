#!/usr/bin/env bash
# Only the tag-scoped GitHub Actions job receives a pub.dev identity.
set -euo pipefail
cd "$(dirname "$0")/../.."
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_EVENT_NAME:-} == workflow_dispatch ]]
[[ ${GITHUB_REPOSITORY:-} == natvly/natively && ${GITHUB_REF_TYPE:-} == tag ]]
version=$(awk '/^version: / {print $2}' packages/natively/pubspec.yaml)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-beta\.[0-9]+$ ]]
[[ "$GITHUB_REF_NAME" == "v$version" && "$GITHUB_SHA" == "$(git rev-parse HEAD)" ]]
bash tool/distribution/check_release.sh
gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_SHA/pulls" |
  jq -e --arg sha "$GITHUB_SHA" 'any(.[]; .merged_at != null and .base.ref == "main" and .merge_commit_sha == $sha)' >/dev/null

out=$(mktemp -d)
dart pub get
dart tool/distribution/stage.dart "$out/packages" > "$out/order"
bash tool/distribution/archive.sh "$out/release"
bash tool/distribution/archive.sh "$out/windows" --windows-zip
(cd "$out/release" && shasum -a 256 -c natively-sdk.tar.gz.sha256)
(cd "$out/windows" && shasum -a 256 -c natively-sdk-windows.zip.sha256)
"$out/release/sdk/bin/natively" --version | grep -Fx "Natively CLI version $version"
while read -r package; do
  grep -Fx "version: $version" "$out/packages/$package/pubspec.yaml"
done < "$out/order"

# An interrupted upload is resumable only when the registry serves the
# expected files. An HTTP error other than 404 must never trigger a publish.
while read -r package; do
  dir="$out/packages/$package"
  api="https://pub.dev/api/packages/$package/versions/$version"
  metadata="$out/$package.json"
  http=$(curl -sSL --retry 3 -o "$metadata" -w '%{http_code}' "$api")
  case "$http" in
    200) echo "Checking existing $package $version" ;;
    404)
      (
        cd "$dir"
        # The metadata endpoint can precede the dependency solver's index.
        for attempt in {1..30}; do
          if dart pub get; then break; fi
          sleep 10
        done
        dart pub publish --dry-run
        dart pub publish --force
      )
      curl -fsSL --retry 20 --retry-delay 10 --retry-all-errors "$api" -o "$metadata"
      ;;
    *) echo "Unexpected HTTP $http for $api" >&2; exit 1 ;;
  esac
  jq -e --arg name "$package" --arg v "$version" '
    .version == $v and .pubspec.name == $name and
    (.pubspec.platforms | keys) == ["android","ios"] and
    (.archive_sha256 | test("^[0-9a-f]{64}$"))
  ' "$metadata" >/dev/null
  archive="$out/$package.tar.gz"
  curl -fsSL --retry 5 --retry-all-errors "https://pub.dev/api/archives/$package-$version.tar.gz" -o "$archive"
  test "$(shasum -a 256 "$archive" | cut -d' ' -f1)" = "$(jq -r .archive_sha256 "$metadata")"
  mkdir "$out/$package"
  tar xzf "$archive" -C "$out/$package"
  diff -qr -x .dart_tool -x pubspec.lock "$dir" "$out/$package"
done < "$out/order"

cd "$out/release"
gh release create "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --verify-tag \
  --prerelease --latest=false --title "Natively $version" --generate-notes \
  install.dart natively-sdk.tar.gz natively-sdk.tar.gz.sha256 \
  "$out/windows/natively-sdk-windows.zip" "$out/windows/natively-sdk-windows.zip.sha256"

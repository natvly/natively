#!/bin/sh
set -eu

task_source=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
task_flutter=${PINNED_FLUTTER:-/tmp/avatar-flutter3472}
task_expected=d3b14c876900e553bc736ca19295fc09e3853e8e
task_actual=$(git -C "$task_flutter" rev-parse HEAD)
if [ "$task_actual" != "$task_expected" ]; then
  echo "Use the pinned Flutter framework $task_expected through PINNED_FLUTTER." >&2
  exit 1
fi

task_output=$(mktemp -d /tmp/natively-body-submenu-oracle.XXXXXX)
mkdir -p "$task_output/test"
cp "$task_source/pubspec.yaml.txt" "$task_output/pubspec.yaml"
cp "$task_source/pubspec.lock.txt" "$task_output/pubspec.lock"
cp "$task_source/submenu_test.dart.txt" "$task_output/test/submenu_test.dart"
cd "$task_output"
"$task_flutter/bin/flutter" pub get --offline
"$task_flutter/bin/flutter" test --reporter expanded
echo "Oracle files retained at $task_output"

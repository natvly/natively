#!/bin/sh
set -eu

task_source=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
task_output=$(mktemp -d /tmp/natively-native-submenu-probe.XXXXXX)
rg --files "$task_source" | rg '\.txt$' | while IFS= read -r task_file; do
  task_relative=${task_file#"$task_source/"}
  task_relative=${task_relative%.txt}
  mkdir -p "$task_output/$(dirname -- "$task_relative")"
  cp "$task_file" "$task_output/$task_relative"
done

# Remove only the archived disposable build-output path, never a production file.
sed '/layout.buildDirectory = file/d' "$task_output/app/build.gradle.kts" > "$task_output/app/build.gradle.kts.next"
mv "$task_output/app/build.gradle.kts.next" "$task_output/app/build.gradle.kts"
task_sdk=${ANDROID_SDK_ROOT:-/Users/binemmanuel/Library/Android/sdk}
printf 'sdk.dir=%s\n' "$task_sdk" > "$task_output/local.properties"
echo "Disposable probe ready at $task_output"

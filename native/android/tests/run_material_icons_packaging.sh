#!/usr/bin/env bash
set -euo pipefail

# Unit tests only: no adb, emulator, device or application-source edits.
if [[ $# -ne 2 ]]; then
  echo "Usage: bash $0 <isolated-generated-app> <release-apk>" >&2
  exit 64
fi
app="$(cd "$1" && pwd)"
apk="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
tests="$(cd "$(dirname "$0")" && pwd)"
temporary="$(mktemp -d -t natively-material-icons)"
init="$temporary/init.gradle"
trap 'rm -rf "$temporary"' EXIT
cat > "$init" <<'GRADLE'
gradle.afterProject { project ->
    if (project.path == ':app') {
        project.android.sourceSets.test.java.srcDir(System.getProperty('natively.packaging.tests'))
        project.tasks.withType(org.gradle.api.tasks.testing.Test).configureEach {
            systemProperty 'natively.packaging.apk', System.getProperty('natively.packaging.apk')
            systemProperty 'natively.packaging.results', System.getProperty('natively.packaging.results')
        }
    }
}
GRADLE
cd "$app/android"
./gradlew testDebugUnitTest --tests com.natively.android.MaterialIconsPackagingTest \
  --init-script "$init" --no-daemon --max-workers=2 \
  "-Dnatively.packaging.tests=$tests" "-Dnatively.packaging.apk=$apk" \
  "-Dnatively.packaging.results=$app/build/material-icons-packaging"

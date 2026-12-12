#!/bin/bash
# Build a relocatable SDK. Requires a stable Dart installation.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:?Specify an absolute, new output directory}
[[ "$out" = /* ]]
mkdir "$out"
mkdir -p "$out/bin" "$out/.dart_tool"
dart tool/distribution/stage.dart "$out/.staged" > "$out/framework.list"
find "$out/.staged" -depth -delete
git ls-files --cached --others --exclude-standard -z -- \
  packages/natively_cli/{lib,bin} packages/natively_foundation/lib \
  packages/natively_foundation/THIRD_PARTY_COLOR_LICENSE \
  examples/counter/{android,ios} examples/counter/lib/{main,counter,counter_acceptance_main,box_decoration_surface,environment_surface,scroll_surface,text_input_surface,text_selection_surface}.dart native/ios/Sources native/android/{include,src/main,refresh-dependencies.gradle} \
  tool/native_navigation_probe/shared | while IFS= read -r -d '' path; do
    [[ -f "$path" && ! -L "$path" ]] || continue
    mkdir -p "$out/$(dirname "$path")"
    cp "$path" "$out/$path"
    case "$path" in
      examples/counter/android/*|examples/counter/ios/*) echo "$path" >> "$out/templates.list" ;;
    esac
done
for notice in LICENSE NOTICE THIRD_PARTY*; do
  if [[ -f "$notice" ]]; then cp "$notice" "$out"; fi
done
cat > "$out/.dart_tool/package_config.json" <<'JSON'
{"configVersion":2,"packages":[
{"name":"natively_cli","rootUri":"../packages/natively_cli/","packageUri":"lib/","languageVersion":"3.12"},
{"name":"natively_foundation","rootUri":"../packages/natively_foundation/","packageUri":"lib/","languageVersion":"3.12"}
]}
JSON
cat > "$out/bin/natively" <<'LAUNCH'
#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
exec "${NATIVELY_DART:-dart}" --packages="$root/.dart_tool/package_config.json" "$root/packages/natively_cli/bin/natively.dart" "$@"
LAUNCH
chmod +x "$out/bin/natively"
"$out/bin/natively" --version

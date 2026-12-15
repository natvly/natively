# natively_cli

Command-line tooling, project creation, and build orchestration for Natively.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_cli` owns:

- CLI commands (`natively run`, `natively build`, etc.)
- Tooling entry points
- Project scaffolding templates
- Substrate orchestration (wrapping Flutter Zero / Flutter tooling where practical)

## Non-responsibilities

`natively_cli` does NOT own:

- Framework semantics or Widget definitions
- Layout algorithms
- Internal state reconciliation
- Direct FFI bindings

## Allowed Dependencies

- `natively_foundation`

## Forbidden Dependencies

- `natively_geometry`
- `natively_framework`
- `natively_layout`
- `natively_native_model`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_plugins`
- `dart:ffi`
- `dart:ui`

## Runtime provisioning progress

`natively runtime repair` streams managed-runtime provisioning instead of hiding
long-running subprocess output. Interactive terminals receive coloured stage
output and live transfer updates when the underlying tool reports percentages
or transfer rates.

Useful flags:

- `--verbose` shows all runtime provisioning subprocess output.
- `--no-color` disables ANSI colours.
- Setting the standard `NO_COLOR` environment variable also disables colours.

Captured/non-interactive output remains line-oriented so CI logs are readable.

## iOS signing

When a build reuses the wrong signing identity, run
`natively config --clear-ios-signing-settings` to forget the saved
certificate and provisioning profile choices. The next device build can
prompt for a new selection. This affects other projects and Flutter tools
using the same settings. It leaves installed certificates, profiles and
Xcode project settings intact.

## Application assets

Natively applications declare bundled resources under the Natively-owned
`natively.assets` section of `pubspec.yaml`:

```yaml
natively:
  assets:
    - assets/
    - branding/logo.png
```

Asset paths are resolved relative to `pubspec.yaml`, and directory entries are
expanded recursively. The same project-relative key is used from Dart on both
platforms:

```dart
AssetImage('assets/images/photo.jpg')
```

`natively run` and `natively build` synchronise the declared files into
Natively-managed Android and iOS asset bundles before invoking the managed
runtime. Files removed from the manifest are removed from those generated
bundles on the next sync.

On iOS, the existing ADR-0038 font filter also omits the dedicated
`packages/natively_widgets/assets/MaterialIcons_LICENSE.txt` when it excludes
`packages/natively_widgets/assets/MaterialIcons-Regular.otf`. The font is absent
from iOS's `font_manifest.json`. The package's `assets/NOTICE.md` remains intact:
it attributes both the font and the generated Dart Material icon identities,
whose separate BSD-3-Clause terms are in `natively_widgets/FLUTTER_LICENSE`.
It is not exclusively a notice for the excluded font. A mixed notice must be
retained; only notices applying entirely to excluded assets may be omitted.
Android continues to package the font, its license and the full notice unchanged.
Application fonts, other package fonts and their declared attribution files are
preserved on both platforms, including files with the same names. Filtering uses
the exact package asset keys, never license/notice basenames. Resynchronising
replaces the managed directories, removing stale copies of excluded files.

The Phase 9 manifest surface intentionally supports block-list syntax for
`natively.assets`. Asset paths must be relative, portable forward-slash paths;
absolute paths, parent traversal, and symbolic links are rejected.

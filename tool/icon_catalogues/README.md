# Icon catalogue inputs

These are recorded API identifiers and version facts, not symbol artwork.

Regenerate and verify without a locally installed source SDK:

```sh
dart run tool/generate_material_icons.dart
dart run tool/generate_sf_symbols.dart
dart run tool/generate_material_icons.dart --check
dart run tool/generate_sf_symbols.dart --check
dart test test/tool/sf_symbols_availability_test.dart
```

Refresh inputs deliberately, reviewing the resulting API diff:

```sh
dart run tool/generate_material_icons.dart --import /path/to/pinned/flutter
dart run tool/generate_sf_symbols.dart --import
```

The Material importer reads commit `d3b14c876900e553bc736ca19295fc09e3853e8e`
regardless of the SDK checkout's current branch. Its BSD-3 notice is in
`packages/natively_widgets/FLUTTER_LICENSE`. The packaged font has its own
unchanged licence in `packages/natively_widgets/assets/MaterialIcons_LICENSE.txt`.

The SF importer runs on macOS and records the OS build and SHA-256 hashes of
CoreGlyphs name availability, alias, restriction and legacy direction metadata.
Normal generation uses the recorded snapshot on every platform. Importing newer
metadata is a reviewed API update, never an automatic CI refresh. No artwork,
proprietary implementation code, or restriction prose is included.

Names become lowerCamelCase. Numeric starts and reserved `case`/`return` names
use a `symbol` prefix. Collisions fail. Newer OS symbols remain available as
constants, carrying `introducedIn`; iOS rejects unavailable selections and logs
the required/actual versions without substituting another resource.

See `SF_SYMBOL_EXCLUSIONS.md` for every excluded name and its reason. Directional
admission is curated; only the existing `arrowBackward` pair is admitted, with
verification on iOS 27 only. See ADR-0038 for the older-iOS acceptance gate.

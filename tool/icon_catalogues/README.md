# Icon catalogue inputs and public SF Symbols contract

These inputs contain API names, version facts and usage annotations. Apple owns
SF Symbols; UIKit supplies the artwork at runtime. No Apple artwork, font
outlines, replacement drawing or proprietary executable implementation is bundled.

## Identified public baseline

The SF baseline is Apple's publicly downloadable **SF Symbols 27.0, build 140**:
[Apple catalogue page](https://developer.apple.com/sf-symbols/),
[disk image](https://devimages-cdn.apple.com/design/resources/download/SF-Symbols-27.dmg).
Disk image SHA-256:
`f8270edb890e66959382d8432c38469af35f0b1b4e6af96b4f8d5b845957d7a2`.

The app's `Contents/Resources/Metadata/name_availability.plist` is the public
release inventory: **9,524 names**, all admitted with their own iOS introduction
versions. Public directional, localized and **998 alias names** are included.
Aliases retain their selected resource name and introduction version; they are
not rewritten to the target or assigned the target's introduction date.

The importer also reconciles `name_aliases.strings` and `legacy_aliases.strings`.
**53 legacy-only aliases** have neither an entry in that public release inventory
nor a published introduction version. Each is recorded in
[the generated exclusion ledger](SF_SYMBOL_EXCLUSIONS.md). This does not assert
that they are private, unavailable, or excluded merely because they are aliases.
Their release/public-API provenance needs evidence before admission. Completeness
here means every name in the identified public release inventory is represented,
and every additional metadata candidate has an explicit disposition; it does not
claim to cover every historical/internal name or future Apple release.

App metadata and download digests are recorded in `sf_symbols.json`. CoreGlyphs
is used only to supplement symbol usage conditions, after its complete
name/year map is checked against the public app inventory. System metadata alone
does not prove public API status. The 663 directly annotated names are admitted;
conditions also follow alias chains so another spelling cannot bypass them.

## Usage conditions and attribution

Technical availability is separate from Apple's permission to use a symbol.
Generated API comments preserve each annotated symbol's **unmodified / only to
refer to the specified product or service** condition and identify Apple as the
source. Review the app's current licence, symbol inspector and
[Apple's SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)
before shipping. In particular, Apple's guidance restricts use in app icons,
logos and trademarks. Admission does not grant artwork or trademark rights.
The snapshot records referent facts rather than copying artwork or bulk licence
text. Names and SF Symbols remain attributable to Apple Inc.

## Native direction and availability

Use any entry as `Icon.adaptive(material: ..., sfSymbol: SFSymbols....)`.
Selections are independent: Android consumes the Material identity, iOS the
SF Symbol. No consumer-specific symbol API or renderer is added.

`arrowBackward` preserves the existing curated `arrow.left` / `arrow.right`
selection from `Icon.textDirection ?? Directionality`. All other names travel
unchanged to UIKit. A null pair / `directional == false` means no Dart-selected
fixed pair; it does **not** mean UIKit cannot adapt the image. Explicit `.rtl`
and language/script forms retain their native meaning. Natively never synthesizes
mirroring or substitutes a locale/direction variant.

For native-owned names, Dart direction cannot promise a particular image form.
Configured button and bar-item images can adapt to the displaying native traits;
a standalone `Icon` uses a UILabel text attachment, whose checkmark-bubble form
followed initial app/window direction on the verified runtimes even when local
traits/semantics changed. A semantic direction property alone is not a uniform
SF Symbol direction control. Natively does not override bar traits, sibling
ordering or native rendering to manufacture consistency. This describes the
existing attachment implementation; it does not admit a new inline icon span API.

`introducedIn` is the Apple minimum iOS version, **not** a device capability query.
All newer constants remain accessible in Dart. The shared native resolver checks
the running version and then requires UIKit lookup to succeed. An unavailable
selection rejects measurement or the mutation batch with the existing error
status and a native log naming the resource, required version and actual version.
Mutation prevalidation retains previously committed UI when it rejects a batch;
that is an error, not an intentional fallback to the previous glyph. There is no
unrelated glyph, empty-image fallback or deliberate native crash. Applications
must choose an available resource explicitly for their deployment/runtime needs.
No new runtime availability API or fallback contract is introduced.

See the [runnable Natively example and verification report](../../docs/tasks/sf_symbols_catalogue_2026-11-04/README.md).
Runtime evidence is scoped to iOS 26.4 and 27.0; older introduction dates are
metadata facts, not older-runtime rendering evidence. The public surface remains
experimental and Phase 15 remains open.

## Generation and deliberate refresh

Normal regeneration needs no installed Apple SDK or app:

```sh
dart run tool/generate_material_icons.dart
dart run tool/generate_sf_symbols.dart
dart run tool/generate_material_icons.dart --check
dart run tool/generate_sf_symbols.dart --check
dart test test/tool/sf_symbols_availability_test.dart
```

On macOS, obtain the identified download from Apple, mount it read-only, and
expand the package into a temporary directory with `pkgutil --expand-full`.
The recorded package path is
`SFSymbolsPackage.pkg/Payload/Applications/SF Symbols.app`. Do not install or
copy artwork into this repository. Refresh explicitly, reviewing the API diff:

```sh
dart run tool/generate_sf_symbols.dart --import \
  '/temporary/package/SFSymbolsPackage.pkg/Payload/Applications/SF Symbols.app' \
  '/temporary/SF-Symbols-27.dmg'
dart run tool/generate_sf_symbols.dart --check
dart run tool/generate_material_icons.dart --import /path/to/pinned/flutter
```

The SF importer fails on inventory disagreement, missing release versions,
unknown restriction formats, alias cycles/missing targets, changed existing
availability or removed existing public names. Normal generation independently
reconstructs admission from the recorded source facts and checks the snapshot.
Neither import nor generation filters by direction, locale, alias status or
usage restrictions. No automatic CI refresh changes the baseline.

Names become lowerCamelCase; numeric starts and all Dart reserved words receive
a `symbol` prefix (`symbol0Circle`, `symbolCase`, `symbolReturn`). All previous
6,171 identifiers are retained. A new collision receives `Name` plus the original
name's full UTF-8 hexadecimal encoding; sorted processing and further suffixing
make assignment deterministic and injective. Invalid names fail explicitly.

The Material importer reads commit
`d3b14c876900e553bc736ca19295fc09e3853e8e` regardless of SDK checkout branch.
Its BSD-3 notice is in `packages/natively_widgets/FLUTTER_LICENSE`. The packaged
font retains `packages/natively_widgets/assets/MaterialIcons_LICENSE.txt`.

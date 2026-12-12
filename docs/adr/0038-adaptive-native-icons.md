# ADR-0038: Explicit adaptive icons (Material on Android, SF Symbols on iOS)

- **Status:** Accepted for implementation (owner, 2026-10-21): explicit pairing,
  independent selections, admitted symbol weight and per-icon fixed-symbol
  selection. Subsequent owner approvals cover SF Symbols-only iOS icons and
  natural standalone symbol bounds through v6 record kind 2, and exposure of newer symbols with explicit availability errors. This accepts the implementation approach, **not** unverified
  cross-version behaviour. Directional-symbol behaviour is verified on iOS 26.4
  and 27.0; other versions, including supported iOS releases before iOS 26, remain an **open acceptance
  gate** (see RTL). The surface stays
  experimental until it is resolved or the owner accepts the limitation.
- **Date:** 2026-10-21 (revisions 2–4 the same day)
- **Catalogue amendment (owner, 2026-11-04):** the accepted
  [complete public catalogue / UIKit direction policy](#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04)
  supersedes the earlier admission restriction and uniform fixed-direction promise.
  The fixed `arrowBackward` pair is retained; other names use native direction.
- **Supersedes:** revision 1's automatic host-owned mapping (kept below as
  history).
- **Scope:** Phase 15 Stage 3, adaptive controls: icon content of `Icon`,
  standalone `IconButton` and hosted `AppBar` actions.
- **Amends:** [ADR-0037](0037-button-content-projection-and-native-fitting.md)
  (its "no glyph substitution with SF Symbols" rule, and the measurement v5 icon
  record) and [FFI_ABI](../FFI_ABI.md) (measurement v6 and v7 capabilities).
- **Preserves:** [ADR-0001](0001-layout-in-dart-no-yoga.md),
  [ADR-0003](0003-single-mutation-pipeline.md),
  [ADR-0012](0012-native-text-measurement-and-styling.md) and ADR-0037's fitting,
  accessibility and identity rules.

## Summary

Developers pair a Material icon and an SF Symbol explicitly:

```dart
IconButton(
  icon: Icon.adaptive(
    material: Icons.save,
    sfSymbol: SFSymbols.squareAndArrowDown,
  ),
  tooltip: 'Save',
  onPressed: save,
)
```

On Android the Material icon renders; on iOS the SF Symbol renders. The two
selections are independent. `Icons` keeps Flutter's Material identities and
meaning. A plain built-in Material icon on iOS fails with an actionable error.
SF Symbols travel as an explicit resource kind, which needs a measurement ABI
version, and render as live native symbol images.

## Context

- **Owner direction (2026-10-21):** explicit platform pairing through
  `Icon.adaptive`; no automatic reinterpretation of `Icons.save`; no implicit
  Material fallback on iOS. Later the same day the owner made iOS icons **SF
  Symbols only**, which supersedes an earlier exception for custom font icons
  (see *Font-backed icons on iOS*).
- **Implementation before this ADR (historical):** `IconData(codePoint, {fontFamily,
  fontPackage, matchTextDirection})` names a glyph in a declared bundled font.
  `Icons` admits `save`, `check` and `arrow_back` from the MaterialIcons font
  shipped by `natively_widgets` (CC BY 4.0; see the shipped font licence).
  - The `Icon` leaf publishes `fontGlyph` (selector, code point, square) and
    mirrors `matchTextDirection` glyphs with a Dart transform.
  - IconButton and AppBar items send `buttonIconTag` (0 none, 1 glyph, 2 empty
    square), `buttonIconSelector`, `buttonIconCodePoint`, `buttonIconSize` and
    `buttonIconMirror`. Measurement v5 carries the same icon as a font glyph.
  - Each host draws icons in one place (`NativelyTextStyleResolver.bundledGlyph`
    on iOS and Android), so standalone IconButtons and AppBar actions already
    share resolution and measurement.
- **Android has no platform Material Icons API:** the `material-icons` artefacts
  are Jetpack Compose only, and MDC/AppCompat drawables are private. The bundled
  MaterialIcons font remains Android's Material source.

## Pinned Flutter audit (3.47.2 / Dart 3.13.2, `d3b14c87`)

| Surface | Baseline | This proposal |
|---|---|---|
| `Icon` | One constructor; 14 fields (`icon`, `key`, `size`, `fill`, `weight`, `grade`, `opticalSize`, `color`, `shadows`, `semanticLabel`, `textDirection`, `applyTextScaling`, `blendMode`, `fontWeight`). **No `Icon.adaptive`.** | `Icon.adaptive` is a **Natively extension**. The plain constructor is unchanged, except the iOS font-icon rejection and native symbol sizing below. |
| `.adaptive` naming | Material widgets such as `Switch.adaptive`, `Checkbox.adaptive`, `Radio.adaptive`, `Slider.adaptive`, `CircularProgressIndicator.adaptive`, `RefreshIndicator.adaptive` and `AlertDialog.adaptive`, plus `Icons.adaptive`. All choose a variant **automatically** by platform. | Natively's `Icon.adaptive` reuses the name but takes an **explicit pair**; the difference is documented. |
| `Icons` | 8,825 `static const IconData` (Material) | All 8,825 identities admitted on Android, generated from the pinned source. |
| `Icons.adaptive` / `PlatformAdaptiveIcons` | 20 getters choosing Material variants by platform | Unchanged; remains deferred. |
| `CupertinoIcons` | An SDK class of 1,322 `IconData` constants in the `CupertinoIcons` font from the `cupertino_icons` package | Not admitted. It is an icon **font**, not Apple's system symbols, so the new catalogue is named `SFSymbols`, not `CupertinoIcons`. |
| `IconData` | `codePoint`, `fontFamily`, `fontPackage`, `matchTextDirection`, `fontFamilyFallback` | Unchanged. |
| `SFSymbol`, `SFSymbols` | No Flutter equivalent | **Natively extensions.** |

**Compatibility deviation:** on iOS, `Icon(Icons.save)` fails where Flutter draws
the Material glyph. Natively does not claim Flutter rendering compatibility for
icons on iOS.

## Proposed public API

```dart
/// An Apple system symbol, identified by its SF Symbols name.
final class SFSymbol {
  const SFSymbol._(this.name, {required this.introducedIn, this.leftToRight, this.rightToLeft});
  final String name;
  final String introducedIn;
  /// Optional curated fixed pair. When null, UIKit owns native adaptation.
  final String? leftToRight;
  final String? rightToLeft;
  // value equality and hashCode
}

/// Admitted SF Symbols (Natively extension; not CupertinoIcons).
abstract final class SFSymbols {
  static const squareAndArrowDown = SFSymbol._('square.and.arrow.down', introducedIn: '13.0');
  static const checkmark = SFSymbol._('checkmark', introducedIn: '13.0');
  static const arrowBackward = SFSymbol._('arrow.backward', introducedIn: '14.0',
      leftToRight: 'arrow.left', rightToLeft: 'arrow.right');
}

class Icon {
  const Icon(IconData? icon, {/* existing admitted parameters */});

  /// Explicit platform pairing (Natively extension).
  const Icon.adaptive({
    Key? key,
    required IconData material,
    required SFSymbol sfSymbol,
    double? size,
    Color? color,
    String? semanticLabel,
    TextDirection? textDirection,
    bool? applyTextScaling,
    FontWeight? fontWeight,
  });

  final IconData? icon;    // the Material icon for Icon.adaptive
  final SFSymbol? sfSymbol; // null for plain Icon
}
```

- **Consumers are unchanged.** `IconButton.icon` stays widget composition, and
  AppBar actions remain `IconButton`s. No `sfSymbol` parameter is added to
  IconButton, AppBar or any other consumer.
- **Both inputs are required and validated on both platforms.** Each is consumed
  on its own platform; neither is silently ignored. The iOS host never sees the
  Material icon, and the Android host never sees the symbol.
- **The two selections are independent.** Any admitted Material icon may be
  combined with any catalogued SF Symbol; Natively enforces no pairing table and
  does not judge whether the two match. The initial validation set had three symbols,
  and the combinations used in examples and demos (`save` with
  `squareAndArrowDown`, `check` with `checkmark`, `arrow_back` with
  `arrowBackward`) are only examples.
- `SFSymbol`'s constructor stays private, so only catalogued,
  availability-checked symbols can be named (decision 3).

## Font-backed icons on iOS (SF Symbols only)

*Owner clarification, 2026-10-21. This supersedes the earlier exception that
let custom font icons render on iOS.*

- On iOS, `Icon.adaptive` renders its SF Symbol, and **every non-null
  font-backed `IconData` fails** in Dart before anything is sent. That covers
  Natively's built-in MaterialIcons, an application font and any other package's
  font alike. The error is actionable:

  ```text
  Icons.save is font-backed. On iOS, Natively renders icons only as SF Symbols
  and does not draw icon fonts. Use Icon.adaptive(material: Icons.save,
  sfSymbol: ...) with any entry of SFSymbols. To show glyphs from your own font
  on iOS, integrate the font in your app yourself; Natively icons will not load
  or render it.
  ```

  For a custom font the label names the code point and family instead, for
  example "The font icon 0xe001 (font family 'AppIcons')".
- The same rule applies wherever such an `Icon` is composed: standalone `Icon`,
  `IconButton` (including a zero-size icon), AppBar actions and
  `TextButton.icon`. The message does not propose a symbol, because the
  selections are independent.
- **Empty icons stay valid:** `Icon(null)` remains an empty square (kind 2) on
  both platforms.
- **Developers' own fonts:** an app may install and integrate a font itself, for
  example for text. Natively's icon API neither does that work nor implicitly
  renders such a font as an icon.
- **Removed on iOS:**
  - the icon-font rendering path (`fontGlyph` on the leaf, kind 1 in button,
    bar-item and measurement requests);
  - automatic bundling and registration of Natively's MaterialIcons font. The
    CLI's asset sync omits that one font from the iOS bundle and manifest.
  - Packaged text fonts and their registration are unchanged.
- **Android is unchanged:** Material rendering through the bundled font, and
  custom font icons, as before. The shipped MaterialIcons resource has only
  the regular (400) static face. A non-400 `Icon.fontWeight` for that resource
  fails in Dart with an actionable error before transport; it does not request
  synthetic bolding or fall back to 400. Custom font selectors retain their
  declared weight. Apply SF Symbol weight only on iOS when sharing an adaptive
  icon with this Material font (for standalone buttons, use
  `IOSIconButtonStyle.symbolWeight`).
- This is the recorded Flutter compatibility deviation: Flutter would draw these
  glyphs on iOS.
- A review finding asked about switching between a custom-font icon and an SF
  Symbol. It is resolved by rejecting the font-icon configuration on iOS, not by
  implementing the transition. SF Symbol to SF Symbol updates keep the native
  node.

## Layers and ownership

| Stage | Owner | Responsibility |
|---|---|---|
| Selection | Developer | Chooses the pair with `Icon.adaptive`. On iOS only its SF Symbol is rendered; font-backed icons are Android-only. |
| Platform resolution | Natively widgets (Dart) | Picks the platform's resource from the pair, using the existing measurement context platform. Rejects every font-backed icon on iOS, and SF Symbols on a host without v6. Produces an explicit resource description. |
| Transport | Mutation pipeline and measurement ABI | Carry the resource kind explicitly (below). |
| Native resolution, measurement and rendering | iOS / Android host | Resolve the resource to a native image (`UIImage(systemName:)` on iOS; the bundled font on Android), measure it and render it. Reject an unavailable resource explicitly. No host-side semantic mapping table. |

## Transport and measurement representation

A resource kind is explicit in every channel. SF Symbols are never encoded as
font glyphs.

| Kind | Meaning | Fields |
|---|---|---|
| 0 | none | — |
| 1 | font glyph (existing; **Android only**, rejected by the iOS host) | face selector, Unicode scalar, face weight |
| 2 | empty square (existing) | size only |
| **3** | **system symbol (new)** | symbol name (UTF-8) |

- **`Icon` leaf (mutation property):** `fontGlyph` for kind 1 (Android only; the
  iOS host has no such property and rejects it) and `systemSymbol` = JSON
  `[name, pointSize, weight]` for kind 3. A node carries at most one of the two. For kind 3 the name is the already direction-resolved
  resource (a curated fixed variant or the selected native-owned name), and
  Dart sends no mirror transform.
- **Button and bar-item icon (mutation properties):** `buttonIconTag` admits 3;
  new `buttonIconSymbol` (string, the direction-resolved name). For kind 3 the
  selector and code point are absent, `buttonIconFontWeight` carries the symbol
  weight, and `buttonIconMirror` must be false. The control's existing
  `textDirection` keeps its current meaning (title and layout); it does not
  uniformly force a native-owned symbol variant. UIKit can adapt the image to
  native traits independently of this property.
- **Measurement v6 (`natively_<platform>_content_button_measurement_abi_version`
  = 6, mappingVersion 4):** preserves the v5 button record layout, admits
  `iconTag` 3, and adds the standalone symbol record described below.
  - For tag 3, the scalar and mirror must be zero. The u16 weight field carries
    the symbol weight (100–900 in steps of 100). The R-byte field (renamed *icon
    resource name*) carries the symbol name, at most 65,535 bytes, instead of a
    face selector. The record length formula is unchanged.
  - The context resource identity for tag 3 includes the running OS version,
    because system symbol metrics can change with the OS. Metric keys include the
    symbol name and weight.
- **Capability and versioning:** the iOS host advertises 6. Android stays at 5:
  Dart never sends tag 3 there, and a v5 host rejects it if it arrives. Dart sends
  kind 3, in measurement or properties, only to a host advertising 6. Otherwise
  it fails loudly before transport. That check sits in the shared resolution, so
  the standalone `Icon` leaf, `IconButton` and AppBar actions all enforce it.
  Capability lookup becomes 6 → 5 → 4 → 3.
  Mutation ABI v5 framing is unchanged; the new property names are gated by the
  same capability.

### Standalone symbol measurement record (owner-approved amendment)

NATM/NATR v6 additionally admits **record kind 2**, distinct from the icon
resource tags above. This is part of the experimental v6 contract; a host
without this record rejects it explicitly, with no square fallback.

A request batch is homogeneous. Each little-endian request record contains:
`length:u32`, `kind:u16=2`, `flags:u16=0`, `mapping:u32=4`,
`contextSerial:u64`, `resourceIdentity:string16`, `locale:string16`,
`density:f64`, `symbolName:string16`, `pointSize:f64`, `weight:u16`,
`reserved:u16=0`. A string16 is a u16 UTF-8 byte length followed by those bytes.
Record length is 46 plus the three string byte lengths. Existing limits apply:
1 MiB per record and 16 MiB per complete request. Names and context strings
are nonempty; size is finite in (0,4096], weight is 100–900 in steps of 100.
Context must match the current host. Resolution is a pure UI-thread query.

The NATR record uses the existing 52-byte intrinsic-result shape with kind 2:
length, kind, zero flags, status, width/height f64, eight reserved zero bytes,
zero f64 baseline and echoed contextSerial. Width/height are the configured
live image's natural point bounds. Existing statuses apply: -101 unknown kind,
-102 unsupported mapping, -103 invalid fields, -104 stale context, -105 resource
resolution failure, -106 invalid result, -107 response capacity. Entire batches
are decoded and validated before cache publication. Text and button records
and Android's v5 capability are unchanged.

## Availability

- **Admission:** every name in the identified public Apple release inventory,
  including aliases, localized/directional variants and usage-conditioned names.
  See the accepted 2026-11-04 amendment. A missing fixed direction pair is not
  an exclusion. Newer symbols are exposed even above the iOS 16 minimum.
- **Runtime:** the shared host resolver checks the actual OS version against
  metadata, then requires `UIImage(systemName:)` to succeed. Failure rejects the
  property or measurement request, with an actionable native log; never a
  Material glyph, another symbol, or empty-image fallback.

## Catalogue expansion (updated 2026-11-04)

The owner approved exposing newer symbols with explicit availability errors.
The original three-symbol validation set has been expanded to **9,524 public
SF Symbols** and **8,825 pinned Flutter Material identities**. The selections
remain independent; no semantic pairing table exists.

### Reproducible inputs and generation

`tool/generate_sf_symbols.dart` generates the Dart catalogue, the native
availability table, and an exclusion report from the recorded public names and
version facts in `tool/icon_catalogues/sf_symbols.json`. The snapshot records the
Apple SF Symbols 27.0 app (build 140), public download digest, source macOS build
and SHA-256 of app availability/alias inputs and system usage annotations. Import
is an explicit `--import /path/to/app /path/to/download.dmg` operation on macOS.
Normal generation and `--check` use
recorded inputs, so a CI OS update cannot silently change public API. No artwork,
font outlines or proprietary executable implementation is copied. Required usage
conditions are recorded as referent facts and documented with Apple attribution.

Dotted names become lowerCamelCase. Numeric starts use `symbol` (for example,
`0.circle` becomes `symbol0Circle`); Dart keywords `case` and `return` use
`symbolCase` and `symbolReturn`. All Dart reserved words are prefixed. Existing
6,171 identifiers win collisions; new collisions receive `Name` plus the full
UTF-8 name's hexadecimal encoding, deterministically. No name is silently lost.
Entries expose their Apple introduction version as
`SFSymbol.introducedIn`. These are intentional Natively extensions.

`tool/generate_material_icons.dart` imports the exact pinned Flutter revision
with `--import /path/to/flutter`, records identifiers/code points/mirror flags,
and generates `icons.g.dart` plus the diagnostic code-point/name table. All
8,825 constants preserve Flutter identities and `matchTextDirection`. The
existing `fontPackage: 'natively_widgets'` deviation remains. The original
Flutter BSD-3 licence accompanies the package; the existing unmodified font and
its separate licence remain unchanged. `Icons.adaptive` and its 20 getters remain
deferred, not silently emulated.

### Admission and deferred names

All **9,524** names in the public app's release inventory use the shared native
resource path, including **998 public aliases**. **53 additional legacy-only
aliases** are absent from that release inventory and have no published iOS
introduction. They are excluded for that evidence gap, not because aliases are
disallowed or because they have been established to be private. See
[the generated exclusion report](../../tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md):
every candidate is accounted for. Apple usage conditions are retained; admission
is technical API access, not a grant of artwork or trademark rights.

`arrowBackward` remains the one curated direction entry. Its `arrow.left` and
`arrow.right` resources have direct fixed-variant rendering evidence on iOS
26.4 and 27.0, despite
being present in Apple's legacy-flippable list. They are now public entries as
well as transport resources. The visual acceptance gap for supported iOS releases before iOS 26 remains open.
Other names, including explicit `.rtl` forms, are admitted with UIKit-owned
direction, without inferring behavior from spelling.

### Newer-symbol availability

Newer symbols are exposed, including iOS 27 entries. The shared native resolver
compares the recorded introduction version with the actual OS version before
calling UIKit, and still requires `UIImage(systemName:)` to succeed. A failure
logs the symbol name, required version when known, actual OS version and an
instruction to select an available symbol explicitly, then rejects the request.
There is no substitute, Material fallback, or empty image. All three consumers
share this check. The existing v6 boundary retains its rejection status; the
detailed availability diagnostic is in the native app log, not a new wire
payload. The opaque measurement resource identity is not parsed as an OS API.

### Validation and limits

- Deterministic regeneration checks run from recorded inputs on any CI OS.
- Catalogue tests compare all Material identities and mirror flags, inspect the
  shipped font cmap for every code point, and verify SF admission/availability.
- The historical pre-amendment native sweep resolved all **6,173** resources (6,171 public entries plus
  the fixed arrow variants) on iOS 27.0, comparing intrinsic geometry with direct
  UIKit configuration. Existing shared fitting, wire and RTL tests also pass.
- Pure version-boundary tests establish rejection before iOS 17 and acceptance
  at/after iOS 17 for a known iOS-17 symbol. They do **not** claim to run iOS 16.
- Prior hosted leaf/AppBar/IconButton evidence remains applicable to unchanged
  rendering and transport paths. The catalogue-wide amendment's fresh sweeps,
  inventory reconciliation and visual comparisons are recorded in the
  [2026-11-04 report](../tasks/sf_symbols_catalogue_2026-11-04/README.md).

Apple's [SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)
identifies OS availability and usage restrictions. Public names with usage
conditions are admitted with those conditions and attribution preserved under
the 2026-11-04 amendment; no artwork is redistributed. The project's broader public-release licence
choice in [LICENSE_DECISION](../LICENSE_DECISION.md) remains an owner release
gate, not a licence chosen by this implementation.

## RTL

### Evidence (2026-10-21, iPhone 18 Pro Max, iOS 27.0)

Three narrow probes, each building on the last:

1. **Offscreen, partial (superseded as a basis for the decision).** A
   standalone `UIImageView` and `UIButton`, not in a window, rendered with
   `layer.render`, with direction set by `semanticContentAttribute` only. The
   image view mirrored live symbol images in RTL; the button did not. Bitmaps
   were never mirrored. Limits: `UIImageView` is not a Natively container,
   nothing was in a window, and bar items and label attachments were not
   tested. Revision 2 over-generalised this into "rasterise".
2. **Real containers, direction set as Natively sets it.** In the pure-UIKit
   Control app, in a window, captured as XCUITest screenshots: a
   `UIBarButtonItem` in a `UINavigationBar`, a `UIButton` with a configuration
   image, and a `UILabel` with an `NSTextAttachment`. These are the containers
   Natively actually uses for AppBar actions, standalone IconButtons and the
   `Icon` leaf. Direction was applied with `semanticContentAttribute` on the
   button, label, controller view and navigation bar, as Natively does today.
   RTL took effect: the bar's actions moved to the leading side. **No live
   symbol was mirrored in any container**, including `arrow.backward`, an
   `imageFlippedForRightToLeftLayoutDirection()` image, a symbol resolved with a
   right-to-left trait, and an orientation-flipped image.
3. **Real containers with the trait direction set.** The same, plus
   `traitOverrides.layoutDirection = .rightToLeft` on the button, label and
   navigation bar (iOS 17+). **`arrow.backward` pointed right in all three
   containers**; the fixed `arrow.left` stayed pointing left; the RTL-flip flag
   and orientation flips still had no effect.

4. **Fixed variants against the directional form** (offscreen rendering in the
   Control test runner, 128×128 RGBA). `arrow.backward` resolved left-to-right
   is byte-identical to `arrow.left`. Resolved right-to-left, it differs from
   `arrow.right` in 173 bytes (about 0.26%), against 1,199 bytes from the wrong
   direction (`arrow.left`): visually equivalent, not pixel-identical. Neither
   `arrow.left` nor `arrow.right` changed under a right-to-left trait.

What these probes establish, and only on iOS 27.0 (no other runtime is
installed):

- In the three containers Natively uses, a live symbol's rendered direction
  followed the displaying container's trait `layoutDirection`. It did not follow
  `semanticContentAttribute`, or the trait the image was created with.
- In those containers, `imageFlippedForRightToLeftLayoutDirection()` and
  `withHorizontallyFlippedOrientation()` did not change a symbol's rendered
  direction. Other mirroring mechanisms were not tested.
- A directional symbol's fixed variants reproduce its directional forms (above),
  and the fixed variants did not change with trait direction.

### Mechanisms below iOS 17, against Natively's ownership

| Mechanism | Scope | Fits the ownership model? |
|---|---|---|
| `traitOverrides.layoutDirection` on the container | One view | iOS 17+ only. |
| `UIViewController.setOverrideTraitCollection(_:forChild:)` | A child view controller and everything inside it | The UINavigationController is already a child of an existing parent (`NativelyPageNavigation`), so no wrapper is needed for it. But the override would change the trait direction of the bar **and all route content** together: far broader than an icon. Standalone IconButtons and `Icon` leaves are views inside route content, and per-icon use would need a child controller wrapped around each icon, which is ruled out. |
| `semanticContentAttribute` | One view | Available, and already used, but did not affect symbol direction (probe 2). |
| Image created with a trait (`compatibleWith:` or configuration trait) | One image | Re-resolved by the container on iOS 27.0 (probe 2). Not verified on iOS 16. |

So below iOS 17 there is no per-view trait mechanism within the current
ownership model. Whether iOS 16 containers behave like iOS 27's was **not
verified**: no iOS 16 runtime is available here.

### Per-icon direction in the AppBar

An `Icon`'s explicit `textDirection` (or the ambient `Directionality`) decides
only that icon's direction. It must not change the navigation bar's direction,
item order or sibling actions.

- A bar item's image view is UIKit-internal, and `UIBarButtonItem` has no trait
  API on any iOS version. Only `customView` would expose one, and ADR-0037 rules
  that out.
- A trait override on the navigation bar would change the whole bar and every
  sibling.
- So no trait-based rule can give one bar action a direction different from its
  bar, on any version. Rendering direction must be decided before UIKit sees the
  image.

### Proposed rule: direction resolved at selection, rendered as a fixed live symbol

**Historical general rule, superseded 2026-11-04.** The following fixed-pair
behavior remains the contract for `arrowBackward`; it is no longer an admission
requirement or a promise for every symbol. Native-owned names follow the accepted
catalogue amendment below.

1. A directional catalogue symbol carries its two fixed variants
   (`arrowBackward`: `arrow.left` / `arrow.right`). A non-directional symbol
   carries none and never changes with direction.
2. Dart resolves each icon's direction exactly as Flutter resolves an icon's
   direction (`Icon.textDirection` ?? ambient `Directionality`). It sends the
   matching fixed symbol name as the kind 3 resource.
3. The host renders that name as a live native symbol image: no rasterisation,
   no trait override and no mirroring.
4. Because the direction is chosen per icon, an action whose `textDirection`
   differs from the bar or its siblings changes only its own image. The bar's
   `semanticContentAttribute`, item order and the other items are untouched.
   The leaf, standalone IconButton and AppBar behave identically.
5. Admission: each directional catalogue entry is admitted only if a native test
   shows its fixed variants match its directional forms (as in probe 4) and
   don't change with trait direction in the three containers.

Android is unchanged: the Material icon's `matchTextDirection` keeps today's
Natively mirroring.

### Open acceptance gate: directional symbols on other iOS versions

**Fixed-variant rendering is verified on iOS 26.4 and 27.0.** The
[2026-10-23 acceptance matrix](../tasks/stage_3_appbar_evidence/directional_symbols_2026-10-23/README.md)
passes all four direction cases in the real Icon leaf, configured IconButton and
managed AppBar action on both runtimes. Repeating the matrix under a native RTL
window trait also passes: **48/48 pixel comparisons**, with independently drawn
expected and wrong variants on each OS. Leaf/button layers and XCUITest bar
screenshots provide rendering evidence, not merely direction flags.

**Supported iOS releases before iOS 26 remain unverified**, as do other untested releases, including iOS
27.1. This does not close their gate or complete the subphase. The supported
minimum stays iOS 16. No production rendering change, rasterisation, trait
override, mirroring or other compensation was added.

The reason for doubt: Apple's `legacy_flippable.plist` (75 entries) lists
`arrow.left`, `arrow.right` and `chevron.left`, but not `arrow.backward` or
`chevron.backward`. That suggests fixed left/right symbols were mirrored under
right-to-left layout in some context.

Two directions are involved:

- the **icon's resolved direction**: `Icon.textDirection` ?? ambient
  `Directionality`, decided in Dart, which selects the fixed variant;
- the **container's native direction**: `semanticContentAttribute` set by
  Natively, and the trait direction inherited from the window. It is not changed
  for icons.

If some iOS version mirrors a fixed variant according to its container's native
direction, an `SFSymbols.arrowBackward` icon would render as follows (on iOS
26.4 and 27.0 every row renders as intended):

| Icon direction | Container direction | Variant chosen | Intended | If the container mirrors fixed variants |
|---|---|---|---|---|
| LTR | LTR | `arrow.left` | points left | points left (correct) |
| RTL | RTL | `arrow.right` | points right | points **left** (wrong) |
| RTL (explicit override) | LTR | `arrow.right` | points right | points right (correct) |
| LTR (explicit override) | RTL | `arrow.left` | points left | points **right** (wrong) |

So any wrong rendering would happen exactly when the container's native
direction is right-to-left, whatever the icon's own direction. Which container
signal would trigger it (`semanticContentAttribute` or the trait) is also
unverified on the remaining OS versions. Both native LTR and RTL window traits
were covered on 26.4 and 27.0.

The remaining gate is limited to:

- icons whose `sfSymbol` is a directional catalogue entry (today only
  `SFSymbols.arrowBackward`), in all three containers (`Icon` leaf, IconButton,
  AppBar action);
- untested iOS versions, including supported iOS releases before iOS 26 (26.4 and 27.0 are verified).

Non-directional symbols and Android are unaffected.

**Gate:** when a compatible simulator, physical device or CI environment is
available, verify on the remaining untested iOS versions:

- ambient LTR and ambient RTL;
- an explicit RTL override in an LTR context, and an explicit LTR override in an
  RTL context;
- for `Icon`, a standalone `IconButton` and an AppBar action.

Until then the surface stays experimental.

### Alternative considered

Revision 3's rule, a live directional symbol with container trait overrides, was
dropped because:

- it can't give a bar action its own direction on any version;
- below iOS 17 it needs either nothing (unverified inheritance) or a
  controller-wide override.

## Accessibility, sizing and identity

- **Accessibility:** labels come only from `semanticLabel` and `tooltip`, shared
  across platforms. Symbol names are never exposed as labels.
  - Live symbol images keep UIKit's symbol behaviour, such as symbol-aware
    large-content images for bar items. That would be lost only if
    rasterisation were chosen.
- **Sizing (owner-approved native SF Symbol sizing, 2026-10-21):**
  - Explicit icon size or button `iconSize` specifies the **point size of the
    native symbol configuration**. An unspecified iOS button symbol instead
    preserves UIKit's native default, using v7 kind 4 as specified below.
    Standalone leaves retain the 24-point default; explicitly requested text
    scaling also uses a resolved point size.
  - It does **not** guarantee square image bounds, or identical button
    dimensions across platforms. Symbols keep their natural proportions: no
    rasterising, stretching or padding to match Material icon dimensions.
  - This is an **intentional compatibility deviation**. For example,
    `arrow.left` at 24 points is 28 × 22. A kind-1 glyph on Android is a
    24 × 24 image, so an iOS IconButton can differ by a few points.
  - **One configuration for measurement and rendering.** Measurement
    (`fitButton`), configured-button rendering and bar items all build the image
    through the same `systemSymbol(name, size, weight)` call. A native test checks
    that the fitted size equals the allocated button's and that the images
    match.
  - Bar items are not measured by Natively; UIKit owns their geometry.
  - Existing control constraints, explicit tap targets and native identity
    apply unchanged: constraints act on the measured content whatever its kind.
  - **Standalone `Icon` leaf (owner-approved amendment, 2026-10-21).**
    The owner approved natural symbol bounds after the square leaf clipped
    `square.and.arrow.down`. `size` remains the symbol configuration's point
    size. UIKit supplies the configured image's natural bounds through a typed
    intrinsic query; Dart constrains those bounds and positions the leaf.
    Parent maximum constraints smaller than the natural bounds fail loudly;
    neither clipping nor silent size adjustment is admitted. Empty icons and Android glyphs retain
    their square layout. A zero-size symbol needs no native query.
    The existing synchronous measurement service, cache, context and transport
    own this query. No text sentinel, button fitting, new rendering path or
    native structural layout is introduced. Cache identity includes the
    resolved fixed name, point size, weight and complete native context;
    tint is render-only. The retained leaf is invalidated on metric changes.
  - **Weight (decision 5).** `Icon.adaptive`'s `fontWeight` applies to whichever
    resource the platform renders.
    - On Android it selects the Material face, as today.
    - On iOS it maps to `UIImage.SymbolWeight` (100 ultraLight, 200 thin,
      300 light, 400 regular, 500 medium, 600 semibold, 700 bold, 800 heavy,
      900 black); null means 400.
    - The weight is carried explicitly in every channel: the leaf's
      `systemSymbol` descriptor, `buttonIconFontWeight` for buttons and bar
      items, and the v6 weight field. The symbol image is configured with point
      size and weight together.
    - The image cache key and measurement metric key include name, point size,
      weight and OS version. The leaf, IconButton and AppBar therefore render
      and measure the same weight identically.
    - The alternative is to leave symbol weight unadmitted: a non-null
      `fontWeight` resolving to a symbol on iOS fails explicitly, and every
      channel fixes weight at 400.
- **Identity:**
  - `Icon.adaptive` is a constructor of `Icon`, so switching between `Icon` and
    `Icon.adaptive`, or changing either resource, is a compatible update of the
    same element and native node or bar item.
  - Only the image changes. UIKit bar items and Android MenuItems are retained
    under the existing ADR-0037 rules.

## Options

- **A. Explicit pairing with an explicit resource kind on the wire —
  recommended.** As above. It costs measurement v6 and two properties.
- **B. Explicit pairing, with the symbol carried in the existing glyph fields.**
  Rejected: it disguises a system symbol as a font glyph, which the owner ruled
  out.
- **C. Automatic host-owned mapping of `Icons.*` (revision 1).** Superseded: it
  reinterprets Flutter's Material identities.
- **D. A separate symbol widget, or `sfSymbol` parameters on consumers.**
  Rejected: the owner requires `IconButton.icon` to remain composition.

## Verification plan, once approved

- **Dart:**
  - `Icon.adaptive` requires both inputs and has value equality; `SFSymbols`
    entries are well-formed.
  - The platform resolution sends kind 1 on Android and kind 3 on iOS through the
    leaf, IconButton and AppBar paths.
  - Every font-backed icon (built-in, application or package font) fails on iOS
    with the actionable message in `Icon`, `IconButton` and AppBar actions, and
    renders on Android. Empty icons stay empty squares.
  - Capability gating fails loudly without v6.
  - Element and node identity are kept across `Icon` ↔ `Icon.adaptive` and
    symbol changes.
- **Repository:** catalogue availability and restriction checks against Apple's
  metadata, and v6 request goldens built independently of the encoder.
- **iOS host:**
  - The v6 decoder accepts tag 3 and rejects malformed or unknown combinations
    (non-zero scalar or mirror, an invalid weight).
  - An unavailable symbol is rejected before mutation.
  - Live symbol images carry the configured point size and weight. Tint is
    applied. The same name, point size and weight give one cache entry.
  - For each directional catalogue entry, the fixed variants match the
    directional forms under each trait direction, and don't change with trait
    direction in the bar item, button and label containers.
  - An AppBar action with an explicit `textDirection` different from the bar's
    changes only its own image: bar direction, item order and sibling images are
    unchanged.
- **Native flows:**
  - Rerun the managed AppBar and IconButton pairs on iOS, with the demo migrated
    to `Icon.adaptive`, asserting symbol-derived images, labels, RTL and identity.
  - Android flows run unchanged with the migrated demo; the wire is identical
    there.

## Decisions

Accepted for implementation by the owner on 2026-10-21: the explicit pairing
and per-icon fixed-symbol selection, with revision 3's weight and
independent-selection rules. Points 3, 4 and 6 are implemented as recommended
(catalogue-only `SFSymbol`, option A's representation, the three initial
symbols and demo migration). Catalogue expansion is now implemented, including
the subsequent owner decision to expose newer symbols with explicit errors
(see Catalogue expansion). The original approval wording follows as history.


1. Approve the explicit-pairing API: `Icon.adaptive(material:, sfSymbol:)`,
   `SFSymbol` and `SFSymbols`, as Natively extensions named this way.
2. Approve the iOS policy for plain built-in Material icons: an actionable error,
   recorded as a Flutter compatibility deviation, with custom font icons
   unaffected. *(Superseded 2026-10-21: iOS icons are SF Symbols only, and every
   font-backed icon fails on iOS.)*
3. Approve a catalogue-only `SFSymbol` (private constructor, availability and
   directionality checked at admission), or ask for a public `SFSymbol(name)`
   with runtime-only availability failure. *(The catalogue-only model remains;
   the direction-based admission restriction is superseded 2026-11-04.)*
4. Approve option A's representation: resource kind 3, the `systemSymbol` and
   `buttonIconSymbol` properties, and measurement v6 (mappingVersion 4) with the
   capability rules above.
5. Symbol weight: admit it, carried explicitly in every channel and keyed in the
   cache and metrics as specified (recommended), or leave it unadmitted with
   explicit failure.
6. Approve the three initial catalogue symbols (`squareAndArrowDown`,
   `checkmark`, `arrowBackward`). The selections are independent, with no
   enforced pairs. Approve migrating the existing demos and tests to
   `Icon.adaptive` as part of implementation.
7. *(Decided)* Per-icon direction resolved in Dart into a fixed live symbol,
   with no trait overrides and no mirroring on iOS. Cross-version behaviour is
   an open acceptance gate, not a decision taken here. *(Retained for the curated
   `arrowBackward` pair; the 2026-11-04 amendment admits other names with
   UIKit-owned direction.)*

8. *(Decided)* Standalone symbols use native intrinsic image bounds. The owner
   approved the natural-bounds amendment and v6 record kind 2; Dart retains
   constraints and placement. This supersedes the square-leaf clipping gap.

## History: revision 1 (superseded 2026-10-21)

Revision 1 proposed option C: the iOS host maps the three built-in MaterialIcons
code points to SF Symbols automatically, keyed by glyph identity, with no wire
change. The owner first approved it with "no implicit Material fallback", then
superseded it the same day in favour of explicit pairing.

**Superseded checkpoint (resolved 2026-10-21).** At the revision-1 stop, the
uncommitted revision-1 edits left the `Icon` leaf apply site in
`NativelyIosHost.swift` unchanged. At that checkpoint the iOS app did not build
(`NativelyIosHost.swift:6978–6979`). When the accepted implementation began, the
edits were handled as the table below planned: `NativelyTextStyleResolver.swift`
was restored from HEAD and kind 3 added separately. The iOS host and its tests
build again; see the task record's implementation section.

The disposition of each revision-1 edit, all in
`native/ios/Sources/NativelyIos/NativelyTextStyleResolver.swift` unless noted
(applied):

| Edit | Action | Reason |
|---|---|---|
| `builtInSymbols` table (three code points → names) | Remove | Automatic reinterpretation of `Icons.*`; selections are now explicit and independent. |
| `builtInSymbol(selector:codePoint:)` | Remove | Same; selection moves to Dart and travels as kind 3. |
| Automatic branch at the top of `glyphLabel` | Remove | Kind-1 font descriptors must stay font glyphs. |
| Automatic branch at the top of `bundledGlyph` | Remove | Same. |
| `GlyphLabel` enum (font vs image) | Replace | The leaf distinguishes resources by the explicit `fontGlyph` / `systemSymbol` properties, not by inspecting a font selector. |
| `symbolImage(name:size:mirrored:)` rasteriser | Remove | The recommended rule renders live fixed symbols; nothing is rasterised or mirrored on iOS. |
| `NativelyIosHost.swift:6975–6982` (`fontGlyph` apply site; unchanged, now broken) | Restore to its original form for kind 1, and add separate `systemSymbol` handling | It must compile against the kind-1 font path again. |

### Approved correction: native button defaults (21 October 2026)

Owner authorized implementation after comparing the current IconButton with native
SwiftUI buttons. An omitted icon size must remain omitted for iOS controls:
Flutter's 24-point icon default is not an intrinsic UIKit button requirement.
Standalone Icon leaves retain their explicit point-size/natural-bounds contract.

Measurement v7 (mapping 5) adds icon tag 4, a live SF Symbol with native control
sizing. It carries the symbol name and weight in the existing symbol fields;
iconSize must be zero, with tag 4 distinguishing native sizing from an empty icon.
Tag 3 continues to mean an explicitly sized symbol. v7 retains v6 record layouts,
including standalone symbol measurement kind 2, and rejects mismatched mappings.
Hosts advertise v7 before Dart emits tag 4; older hosts fail explicitly rather
than receiving a guessed point size. Android continues to use its v5 Material
resource and sizing contract.

The existing whole-control fitting owner measures the same UIKit configuration
used for display. Dart still applies constraints and positions the native leaf.
No structural layout ownership moves to UIKit.

On iOS 26+, the standard, tonal and outlined constructors use UIKit glass;
filled uses prominent glass. Earlier systems use plain and filled respectively.
Only an explicitly supplied border adds a border. These constructors retain
Material profiles on Android. This is an intentional platform rendering deviation,
not a claim that all four Material visual treatments exist on iOS. UIKit owns
pressed feedback; no replacement press animation is introduced.

### Accepted amendment: explicit iOS control size (22 October 2026)

Owner authorized `iosControlSize` implementation, independent symbol sizing and
unchanged Android Material sizing, with this ADR updated before implementation.
All four standalone IconButton constructors gain nullable `iosControlSize` and
`IOSControlSize { mini, small, medium, large }`, a Natively extension. Null keeps
the native configuration default. On Android the option is explicitly inapplicable:
it produces no property, measurement input or metric identity change. Hosted
AppBar actions reject a non-null value on either platform; the bar owns sizing.

This Class A capability maps directly to UIKit's public
[UIButton.Configuration.buttonSize](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/buttonsize).
It requests a system size, not fixed dimensions. Explicit padding and parent
constraints still apply. Icon.size and Icon.fontWeight configure the image
independently; a larger control need not enlarge an explicitly sized symbol.
UIKit owns fitting, image placement and feedback; Dart owns constraints and
placement. No SwiftUI dependency or synthetic animation is introduced.

Existing owners are extended: widget projection, configured-button intrinsic
request/cache, measurement wire and shared UIKit configuration. The enum is a
closed public selection vocabulary, not a new layout or rendering abstraction.
Measurement v8 / mapping 6 assigns the first reserved byte after brightness to
control size: 0 omitted, 1 mini, 2 small, 3 medium, 4 large. Remaining reserved
bytes stay zero. Nonzero requires iOS, family 2 and v8; old hosts fail explicitly.
The canonical property is `buttonIOSControlSize`, emitted only for non-null iOS
selection, and removal restores native defaults. v3–v7 remain accepted unchanged.
Android retains v5 bytes. Control size participates in measurement cache identity.

Verification: pinned full IconButton inventory remains classified by the existing
API-fidelity audit; this sole new parameter/property is an intentional extension,
not Flutter compatibility. Tests must cover independent native fit/image size,
retained updates and clearing, wire/version rejection, cache distinction, all
constructors, hosted rejection, and identical Android requests/properties.

### Explicit symbol scale correction (22 October 2026)

The owner requested a controlled SwiftUI/UIKit/Natively comparison and correction
without emulating SwiftUI. The same-device probe showed that a point-size/weight
configuration with unspecified symbol scale resolves to large scale inside UIKit
glass buttons. Its pre-attachment UIImage dimensions therefore differ from the
visible image-view dimensions. At point size 40, regular plus measured 42⅓×39 pt
as an image but occupied 54×50⅔ pt after button layout. Direct UIKit and Natively
matched; SwiftUI's font-sized label used medium scale.

An explicitly sized SF Symbol now specifies UIKit `.medium` symbol scale as well
as point size and weight. This completes the resource configuration consistently
for standalone leaves, controls and bar items; it does not add a second renderer,
scale multiplier, new wire field, or public API. Native-sized tag-4 resources
retain their unspecified scale so UIKit continues to choose their defaults.
Control fitting, padding, state feedback and interaction remain UIKit-owned.
The native control may still have different outer bounds from SwiftUI.

The regression must check the laid-out image view, not only UIImage.size or an
oracle that repeats the same incomplete configuration. Compare explicit sizes
against independent UIKit symbols with an explicit medium scale. No Android
resource, measurement, style, or public baseline classification changes.

### Proposed amendment: explicit platform styling (22 October 2026)

Status: Accepted. Owner explicitly approved implementation of the proposed
separation, unchanged Android behavior and architecture compliance.
The owner accepts the existing UIKit-based IOSControlSize vocabulary and requests
separate platform styling. This proposal does not rename its cases.

#### Public shape and scope

All four standalone IconButton constructors gain nullable `iosStyle`:

```dart
IconButton(
  onPressed: save,
  iosStyle: const IOSIconButtonStyle(
    controlSize: IOSControlSize.large,
    symbolSize: 40,
  ),
  style: IconButton.styleFrom(iconSize: 24),
  icon: const Icon.adaptive(
    sfSymbol: SFSymbols.plus,
    material: Icons.add,
  ),
)
```

The initial slice admitted `IOSIconButtonStyle.controlSize` and `symbolSize` only;
the accepted native styling scope below extends it.
`symbolSize` is an explicit iOS-only override for the composed icon, not a control
frame size; it uses the accepted point-size/medium-symbol-scale contract. More
native appearance options require their own audited mapping rather than copying
all ButtonStyle fields. This is a Natively extension, not a Flutter API.

#### Selection and precedence

- With no iosStyle, preserve existing shared style/theme behavior exactly.
- With iosStyle on iOS, use it instead of ButtonStyle and IconButtonTheme.style.
  Those two style sources are explicitly Android-specific in this mode, including
  Material padding, tap-target, visual density, overlay and icon-size properties.
  An empty iosStyle opts into native iOS defaults; it does not fall back to the
  Material style. Document this as intentional platform selection, not ignored
  unsupported input.
- Android ignores the iOS branch by documented platform selection and retains
  the exact existing Material configuration, request bytes and cache identity.
- Owner-approved precedence amendment (23 October 2026): explicitly supplied
  iosStyle.symbolSize, symbolWeight and foregroundColor override Icon.size,
  Icon.fontWeight and Icon.color respectively on iOS. Null fields retain the
  shared Icon value, then the existing native default. Text scaling still applies
  once to the resolved point size. Explicit iOS foreground state colors remain
  active even when Icon.color is supplied; UIKit resolves them over the base
  color in the existing state priority. Android retains shared Icon precedence.
  Direction and resource selection are unchanged; they have no iosStyle override.
- Owner-approved consolidation (23 October 2026): remove the experimental
  top-level `iosControlSize` from all four constructors. Use
  `iosStyle: IOSIconButtonStyle(controlSize: ...)` exclusively. This supersedes
  the original top-level API above; the enum, internal measurement field and
  native ABI remain unchanged. Android retains its Material style resolution.
- Other top-level visual overrides (iconSize, color, disabledColor, focusColor,
  hoverColor, highlightColor, padding, alignment, constraints, visualDensity and
  enableFeedback) conflict with iosStyle and must fail explicitly. Put Material
  overrides in style, shared icon properties on Icon, and structural constraints
  on the parent. This avoids a third ambiguous styling channel.
- Constructor profiles retain their accepted native defaults: filled selects
  prominent glass; the other constructors select glass where available. This
  amendment does not promise four distinct Material appearances on iOS.
- Hosted AppBar actions reject iosStyle, including an empty value, because the
  native bar owns its item configuration. No new AppBar styling scope is admitted.

#### Flutter distinction confirmed (23 October 2026)

Keep this deliberate asymmetry. IOSIconButtonStyle is a Natively-specific
platform override, not Flutter ButtonStyle semantics. With iosStyle supplied on
iOS, ButtonStyle and IconButtonTheme.style do not participate, even for unset
iOS fields. Android continues to use Flutter's explicit child-icon precedence:
Icon.size and Icon.color override the inherited values supplied by styleFrom.
When the child leaves them null, the resolved button style supplies them.
A Material 3 button's style can override its own top-level iconSize/color; that
is distinct from overriding fields on its child Icon.

Verified against the pinned Flutter 3.47.2 sources: widgets/icon.dart resolves
size before IconTheme.size and color before IconTheme.color; material/
button_style_button.dart passes resolved style values through IconTheme; material/
icon_button.dart merges explicit style over button-level options. This does not
claim that Natively reproduces Flutter rendering or every styling parameter.

For Icon.size 20, styleFrom(iconSize: 30), and iosStyle.symbolSize 50, the intended
resolved sizes are Android 20 and iOS 50. Removing Icon.size changes Android to 30
and leaves iOS at 50. Do not reverse Android precedence for symmetry.

#### Ownership and implementation plan

Existing abstractions inspected: IconButton._localStyle, the shared projected
button resolver in text_button.dart, ButtonStyle, IconButtonTheme, the configured
button measurement request, and the accepted UIKit configuration owner.

A small immutable IOSIconButtonStyle value is necessary to select one explicit
platform branch. It does not introduce a renderer, measurement owner or lifecycle
mechanism. Widget configuration and resolution belong to natively_widgets; the
existing native measurement/host path already carries control size and symbol
point size, so no ABI change is required. UIKit continues to own fitting and
feedback; Dart continues to own structural constraints and positioning.

Before implementation, recheck the complete pinned Flutter 3.47.2 IconButton
constructor/property inventory in API_FIDELITY. Preserve existing classifications
and record the new opt-in compatibility deviation explicitly. Do not widen the
shared ButtonStyle or change TextButton behavior.

Required new verification: all four constructors; validation on mount and update;
explicit iOS size/weight/base and state color precedence; null/shared/native fallbacks; separate Android/iOS
style and theme selection; identical Android measurement/property output with
and without iosStyle; retained identity through branch changes; clearing back
to shared styling; old-host rejection for nondefault control size; hosted rejection.
Reuse valid native evidence for the unchanged size/scale and feedback owners.
Update SUPPORTED_SURFACE only after these checks pass. No phase-completion claim.

### Accepted implementation scope: native iOS styling (22 October 2026)

Owner requested the full UIKit styling audit and implementation, keeping Android
unchanged and native behavior UIKit-owned. The exhaustive configuration-member
classification is in ../tasks/ios_icon_button_style_audit.md. Implement the admitted
appearance factories, native base/state colors, content insets, corner style/radius,
border and symbol weight alongside existing size options. Explicit glass variants
require iOS 26; reject unavailable appearances. Null appearance preserves existing
adaptive native defaults, independent explicit selection overrides constructor
profile. For symbol size/weight and foreground color, explicit iOS fields win
over shared Icon values under the 23 October amendment above; other null fields
restore factory defaults. Invalid/conflicting geometry fails.

State colors are finite immutable data with disabled/highlighted/selected/focused
priority, resolved by UIKit's configurationUpdateHandler, not Dart event replay.
They set native base colors, retaining UIKit's transformations and feedback.
Detached fitting and live controls use the same appearance factory. Dart owns
constraints and positioning. Native geometry remains an intrinsic measurement.

Measurement v9 / mapping 7 assigns the two remaining bytes after brightness and
controlSize to iosAppearance (0 legacy/default, 1–12 explicit factories in audit
order) and iosCornerStyle (0 omitted, 1 fixed, 2 dynamic, 3 small, 4 medium, 5 large,
6 capsule). Record lengths remain unchanged; v8 requires those bytes zero. New
values enter request/cache identity. Android keeps its existing protocol/bytes.
Native canonical style/color properties are platform-scoped and validated. iOS
appearance, corner and native color/state additions require mapping 7 so older
hosts fail explicitly. Size-only and weight-only iosStyle use their existing
fields and remain usable on compatible earlier hosts.

Colors, radius and border use existing rendering-property ownership; they do not
change intrinsic fitting. Symbol weight and content insets use existing metric
fields. No new layout engine, renderer, dependency or interaction state machine.
Deferred/not-admitted members are explicitly recorded in the audit and must not
be presented as implemented. Public surface is experimental until verified.

### Review correction: constrained leaves and compatibility (22 October 2026)

The owner explicitly requested fail-loud handling when a standalone symbol's
natural bounds exceed its parent's maximum constraints. Reject that layout with
an actionable error; do not clip, scale, rasterise or change point-size semantics.
Larger minimum constraints may still enlarge the outer frame. Native intrinsic
measurement and Dart structural layout ownership remain unchanged.

Symbol weight alone uses the existing icon-weight field and must not enable the
v9 native-style/background path. Newer content hosts negotiate the highest
client-supported version (currently min(host, 10)), retaining older record support.
Material rejection messages identify code points instead of retaining a generated
name lookup solely for diagnostics. No resource identity or Android rendering
changes.

The attachment-only UILabel line carries a zero-size text font and a zero-origin
live attachment with explicit natural bounds. This removes unrelated default
text ascent/descent; it does not resize or rasterise the symbol. The 8-point
download symbol previously lost ink (7-point drawn height versus 10-point reference
ink in the 1x probe). Native regression coverage includes 8, 12 and 14 points.

## Native button spacing clarification — 23 October 2026

Owner approved retaining native behavior after the controlled spacing comparison.
Row.spacing separates child layout bounds, not painted button surfaces. Dart
owns structural positioning; UIKit and Android MaterialButton own background
geometry inside (or decorating) their measured frames. Natively must not subtract
native background insets from Row spacing or zero Android's native insets to
match Flutter screenshots. No ABI, measurement ownership or public API changes.

For the measured filled/filled-tonal example with Row.spacing 10, iOS 27.0
buttons had 56×56-point frames at x=159 and x=225: exactly 10 points apart.
Android Material 1.13.0 frames were x=364–528 and x=552–716 pixels at density
2.4375: 24 pixels, approximately 10 dp after rounding. Its native icon-button
style retains 4 dp horizontal background insets on both sides, producing an
approximately 18 dp visible gap. Glass border/antialiasing makes the iOS visible
edge approximate (9–10 points), not a second layout boundary.

Flutter's Material 3 comparison gives a 10-unit frame gap in both cases:
with explicit child Icon.size 40 the Material surfaces are 56×56 with a 10-unit
visible gap; at size 24 the 48×48 touch bounds contain 40×40 surfaces, giving an
18-unit visible gap. Thus native Android fitting/background geometry is an
intentional rendering deviation from Flutter, independent of the retained
Flutter property-precedence contract. These dimensions are observed evidence,
not constants promised across themes, densities or OS/library versions.

Evidence: isolated Flutter Android-target widget tests passed on 3.47.6; relevant
icon_button.dart and button_style_button.dart sources were identical to pinned
3.47.2. Live iOS public UIView frames and Android view hierarchy plus screenshots
established native geometry. Material's documented inset behavior is described in
[IconButton guidance](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/IconButton.md).
The adaptive-icon regression tests preserve measured bounds and a 10-unit Row
gap on both platforms, without introducing a padding override. They test Dart
layout/projection, not native painting; the empirical comparison is separate.

## Keyed AppBar groups and per-item backgrounds — approved 23 October 2026

The owner approved options A + D: `AppBar.iosStyle: IOSAppBarStyle` with
`actionGroups: List<IOSBarActionGroup>`, and hosted
`IconButton.iosBarItem: IOSBarItemStyle(sharesBackground: false)`.
These are experimental Natively extensions, not Flutter parameters. Existing
AppBar's 34-entry and IconButton's four 26-entry pinned Flutter inventories in
API_FIDELITY remain unchanged; this does not admit other deferred styling.

A non-null actionGroups list is an exhaustive, ordered partition of the keys on
AppBar.actions (including a key on a transparent wrapper). Every action must have
a unique key, every group must be nonempty, and flattening the groups must equal
the action keys in reading order. Empty groups are valid only as an empty list
for an empty actions list. Conditional actions require a matching group update.
No implicit reordering, unmatched keys or automatic regrouping is permitted.
An item with sharesBackground=false must occupy a singleton declared group;
putting it inside a multi-item group is contradictory and fails before publish.
Null grouping keeps UIKit's automatic adjacency. Null sharesBackground restores
UIKit's true default; false isolates the item, true permits sharing without
crossing an explicit group boundary. iosBarItem is hosted-only; standalone use
fails. IOSIconButtonStyle remains standalone-only.

Dart owns key validation and reading order. Existing NativeNode item identity,
reconciliation, callbacks and retirement own actions. UIKit owns geometry, glass,
interaction and accessibility. The host inserts zero-width UIBarButtonItem
fixedSpace separators between groups, never UIBarButtonItemGroup or customView.
Apple documents that fixedSpace separates shared backgrounds and that
sharesBackground=false isolates an item (the latter is ignored in multi-item
UIBarButtonItemGroup, which this mapping does not use).
Both requests require iOS 26+. Dart rejects them before transport using the
numeric OS version in the host measurement context, naming the setting,
required iOS 26 and actual device version. The same policy applies to explicit
IOSIconButtonStyle glass appearances; omitted appearances retain their existing
native defaults. An absent numeric OS version fails actionably rather than
assuming availability. Native atomic validation remains defense in depth.
There is no fallback spacing or simulated glass. Partition and singleton rules
are validated on every platform; Android ignores only the rendering options and
receives its unchanged MenuItems. IOSAppBarStyle and IOSBarActionGroup compare
ordered values (null groups differ from empty groups); IOSBarItemStyle compares
its nullable sharesBackground and prominent values.
No Android group view, menu divider or inset change is admitted.

Existing scalar property mutations carry appBarIOSActionGroups as comma-separated
positive decimal group lengths, or an empty string for zero actions; null clears
it. buttonIOSBarSharesBackground is a nullable boolean on AppBarIconButton.
Phase A validates the final child count, group/style consistency and OS support
before any UIKit mutation. This is additive property vocabulary, not a new
opcode, record layout, measurement version or node type. Older native builds
reject unknown properties; they must be rebuilt with this feature. Separators
are UIKit configuration, not Dart nodes or callback targets. Unchanged arrays
retain separators; regrouping may replace separators while retaining actions.

Verification must cover invalid partitions, wrapped keys, sparse clearing,
retained action identity, Android property equivalence, host atomic rejection,
and genuine UIKit item configuration in LTR/RTL. Do not claim a particular pixel
gap or complete older-OS verification from iOS 27 evidence.

Sources: Apple's [fixedSpace](https://developer.apple.com/documentation/uikit/uibarbuttonitem/fixedspace())
and [sharesBackground](https://developer.apple.com/documentation/uikit/uibarbuttonitem/sharesbackground).

### Numeric platform availability context — review correction, 23 October 2026

The owner-requested correction extends measurement to v10 / mapping 8. Kind-0
responses append three u32 values: operating-system major, minor and patch.
UIKit supplies these from `ProcessInfo.operatingSystemVersion`; the localized
`operatingSystemVersionString` is not parsed. Resource identity remains an opaque
cache key, independent of feature gating. Older records omit the numeric fields;
explicit glass appearances, actionGroups and sharesBackground then fail in Dart
with an instruction to rebuild/update the host. Known versions below 26 fail
with the setting and device version. Android retains its existing wire/output.

This extends the existing context and transport; native platform facts remain
host-owned and Dart performs availability validation before mutations. Fit and
symbol records retain v9 layouts. Newer hosts negotiate min(host version, 10).
Apple documents the numeric API at
https://developer.apple.com/documentation/foundation/processinfo/operatingsystemversion
and warns against parsing the localized string at
https://developer.apple.com/documentation/foundation/processinfo/operatingsystemversionstring.

### Prominent hosted bar items — owner-requested extension, 23 October 2026

`IOSBarItemStyle(prominent: true)` maps to `UIBarButtonItem.Style.prominent`.
This extends option D through the existing hosted bar-item properties, with no
new renderer, state, opcode or ABI record. Clearing the property or setting it
to false restores `.plain` on the retained item. UIKit owns prominence,
background, glyph contrast, disabled appearance and RTL behavior.

A prominent item is isolated by UIKit even when `sharesBackground` is true.
When explicit `actionGroups` are supplied it must occupy a singleton group,
just like `sharesBackground: false`; inconsistent groups are rejected on every
platform. Without explicit groups, UIKit supplies the isolation. The item's
tint (`Icon.color` / `IconButton.color`) selects its prominent fill, while UIKit
chooses the glyph color; it is not a promise of a tinted glyph. Implementation
is gated on a visible, independent UIKit capture confirming this tint-to-fill
mapping on iOS 27.0. If the capture contradicts it, stop rather than emulate it.

Any non-null `prominent` setting requires iOS 26 through the existing numeric
OS-version gate (measurement ABI v10); missing version fields and older OS
versions fail explicitly before transport. Android ignores this iOS rendering
setting, retaining ordinary MenuItems and identical native output. A native
Android prominence mapping is not admitted: the disposable filled action-view
probe collapsed to zero width in a narrow toolbar while remaining clickable
and focusable, and lacked the normal end inset. No custom action view is added.

The additive nullable boolean `buttonIOSBarProminent` follows the existing
hosted item property path. Atomic native validation checks OS/type and explicit
group consistency. Tests must cover apply/clear with retained identity,
independent UIKit reference geometry/isolation, both-platform validation,
iOS-only emission, numeric availability and unchanged Android output. Runtime
evidence is iOS 27.0 only, not verification of every supported OS version.

Primary contract: Apple documents that
[prominent items](https://developer.apple.com/documentation/uikit/uibarbuttonitem/style-swift.enum/prominent)
are not visually grouped with other items and receive prominence styling.

The pre-implementation capture gate passed: independent UIKit red/blue tint
captures show the fill changing while the glyph remains white. See
[visible probe evidence](../tasks/stage_3_appbar_evidence/prominent_2026-10-23/README.md).
This confirms the owner-authorized mapping on iOS 27.0 only.


### Unified iOS configuration — owner-requested replacement, 23 October 2026

This amendment supersedes the experimental `iosStyle` / `iosBarItem` API and
shared-tint-as-prominent-fill mapping above. The owner requested replacement
without deprecation. IconButton has one `ios: IOSIconButtonConfiguration?` field,
a sealed choice between standalone IOSIconButtonStyle and hosted IOSBarItemStyle.
AppBar likewise uses `ios: IOSAppBarStyle`. Wrong-context cases fail before
configuration, naming the appropriate case; a coloured hosted action uses
`ios: IOSBarItemStyle.prominent(fill: color)`.

IOSBarItemStyle.shared() keeps automatic grouping without an availability request.
IOSBarItemStyle.standalone() isolates a plain item; prominent({Color? fill}) selects
native prominence. Both isolated cases require singleton declared groups on every
platform and iOS 26 through the existing numeric context gate. Null fill preserves
UIKit's default prominent tint. Icon.color and IconButton.color remain glyph-tint
requests; prominent actions reject these and projected textColor on every
platform, directing developers to prominent(fill:). UIKit chooses prominent
glyph contrast. Valid Android menu properties remain unchanged.

The standalone style's contents and precedence are unchanged. Every configuration
has value equality. Existing nullable native properties implement isolation and
prominence; explicit fill uses the existing hosted tint property only for iOS
prominent items. Removing configuration clears those properties on the retained
item. No ABI, rendering path, native type or ownership change is introduced.

Alternatives: keeping two context-sensitive parameters preserves the observed
confusion; a dedicated bar-action widget unnecessarily splits IconButton's existing
projection; SizedBox grouping implies structural spacing rather than UIKit-owned
glass grouping. The sealed choice keeps composition while making configurations
mutually exclusive. Dart validates context and keys, Natively projects properties,
and UIKit owns item geometry, interaction, fill and glyph contrast.

The complete pinned Flutter 3.47.2 inventories remain classified as recorded in
API_FIDELITY (four IconButton constructors, styleFrom, AppBar). These configurations
are Natively extensions, not new Flutter compatibility claims. Reuse the independent
visible iOS 27.0 prominent-fill capture linked above; verify Dart fill isolation,
case validation, clearing and both-platform grouping separately.

Prominent hosted actions reject explicit Icon.color, IconButton.color and
projected textColor on every platform. UIKit chooses glyph contrast; use
IOSBarItemStyle.prominent(fill: color) instead. These inputs are rejected rather
than silently filtered. Android's valid output remains unchanged.

## Approved amendment — native buttons in AppBar.leading and actions, 2026-10-25

**Status: Accepted by owner, 2026-10-25; implementation and runtime admission
pending the validation below.** The owner approved the two-mode native mapping,
constrained native fitting and versioned hosting capability, expanding the scope
to both `AppBar.leading` and `AppBar.actions`. This supersedes the earlier
actions-only proposal and ADR-0037 section I's system-item-only/customView
restriction for these two slots. It does not admit arbitrary toolbar widgets.

The seven constructors below define today's implementation and validation scope,
not a permanent whitelist. Hosting is a shared contract for configurations
expressible through the existing native construction, fitting and event paths.
Adding a constructor within that contract does not by itself require a new
hosting capability version or variant-specific logic inside AppBar.

### Request, inventory and API-fidelity audit

This is an expansion of the documented icon-only hosting capability, not a
correction to an undocumented platform limitation. The current checkout has
exactly these seven public button constructors:

| Class / constructor | Existing content and behavior | Approved hosting |
|---|---|---|
| `Button` | Natively-specific String `label`, nullable `onPressed`, native enabled state; standalone requires finite tight constraints, with no intrinsic-size API | The same native generic button, fitted and allocated by the toolbar host; no Material family or new standalone sizing contract |
| `TextButton` | Mounted single-line plain/representable rich Text; supported style, focus, state and interaction API | Existing configured native text button in an item-owned native control |
| `TextButton.icon` | Optional mounted Icon plus the same title projection, including null-icon label | Existing configured image/title button; retain native gap and placement |
| `IconButton` | Standard icon profile and selected icon | Keep system-item mode where it preserves the complete configuration; otherwise configured native control |
| `IconButton.filled` | Filled icon profile | Configured native control, preserving its profile |
| `IconButton.filledTonal` | Tonal icon profile | Configured native control, preserving its profile |
| `IconButton.outlined` | Outlined icon profile | Configured native control, preserving its profile |

There are no implemented `FilledButton`, `OutlinedButton`, `ElevatedButton`, or
their `.icon` constructors to admit. Filled/tonal/outlined in this inventory
refer to the actual IconButton constructors. `Button` is not Flutter's removed
historical button API and must not be described as a Flutter constructor.

Flutter API verified: pinned `material/app_bar.dart`, `text_button.dart`,
`icon_button.dart`, and the complete existing inventories of ButtonStyle and
styleFrom in [API_FIDELITY](../API_FIDELITY.md#experimental-textbutton-completion--2026-10-11)
and its [Stage 3 re-audit](../API_FIDELITY.md#review-finding-re-audit--2026-10-21).
Baseline: Flutter **3.47.2**, Dart **3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, inspected with `git show` from the
local Flutter repository. AppBar.actions is `List<Widget>?`; the baseline says
IconButtons are typical, not mandatory, and constrains action height to the
toolbar height. Flutter does not require native system menu items.

Approved classifications relative to those complete inventories:

- All 12 TextButton default and 13 `.icon` constructor entries retain their
  current admission, including latest callbacks, focus, controllers, clip and
  semantic role. Their existing content restrictions remain; hosting is no
  longer an additional reason to reject them.
- For each of the four 26-entry pinned IconButton constructors, the 23 entries
  already implemented retain their admission in both slots. The absent
  `splashRadius`, `splashColor` and `mouseCursor` retain their existing
  not-admitted classifications. Natively's additional `ios` field is an
  intentional extension, not a pinned Flutter parameter.
- All 17 admitted ButtonStyle fields, 20 admitted TextButton.styleFrom arguments,
  and 19 admitted IconButton.styleFrom arguments retain their existing native
  mappings. Deferred/not-admitted style entries, theme methods, and Flutter
  rendering implementation members keep their named classifications in the
  linked complete inventories; this amendment does not admit them.
- Of the complete 34-entry AppBar inventory, the button-only hosting restrictions on
  `leading` and `actions` change. Leading remains one widget, with its own native
  sizing and placement constraints; actions remain an ordered collection.
  `leadingWidth`, title, height and the other entries retain their contracts.

Intentional deviations remain native appearance, feedback, single-line title
fitting/truncation and platform toolbar geometry. Arbitrary Widgets in actions
are still not admitted. Neither arbitrary Row/Column/Padding label layout nor
multiple independent image slots are currently supported button content.
Multiple admitted TextSpan runs, the image-plus-title projection, and eligible
Stateless/Stateful/Inherited non-layout component wrappers must continue to
work; do not reject them merely because they contain multiple Elements. No new
label grammar, flattened arbitrary subtree, or additional button family follows
from this amendment.

### Existing restriction and reusable owners

`_AppBarElement.scopedChildElement` admits only IconButton. Hosted
`_TextButtonElement` runs `_validateHosted`, filters the resolved configuration
to item image/tint/state properties, suppresses configured-control events and
does not use `_ConfiguredButtonLayoutNode`. Both hosts represent these nodes as
frameless native items. Their item validators/configuration, accessibility and
click wiring accept only that smaller vocabulary. Widening the Dart type check
would therefore discard supported properties and interactions.

Existing abstractions inspected:

- NativeControl scoped inflation, mounted `_ProjectedTextElement` and
  `_NativeIconTitleElement`, inherited dependencies and keyed reconciliation;
- `_ButtonConfiguration`, `_ConfiguredButtonLayoutNode`, existing generic
  button construction, native configured-button construction/fitting and event
  routing;
- NativeNode native-owned item geometry, existing ordered item mutations,
  Phase A validation and registry lifecycle;
- iOS `barItemConfiguration`, `buttonConfiguration` and UIButton resolver;
  Android `applyBarItem`, `makeConfiguredButton`, `applyConfiguredButton` and
  `NativelyConfiguredButton`;
- the existing optional native capability/version exports and matching
  development-transport boundary.

Reason a new abstraction is necessary: no new public widget, renderer, registry,
label-layout algorithm, scheduler or publication mechanism is necessary. Extend
the existing item representation with an item-owned control mode and constrained
native fitting. This is nevertheless an ownership/ABI extension, not merely
another permitted icon property.

### Approved native representation and ownership

1. Preserve system-item mode for existing default icon configurations that it
   fully represents, including explicit IOSBarItemStyle. Do not silently erase
   styles or interaction callbacks to keep a configuration in this mode.
2. Use `UIBarButtonItem(customView: existingNativeButton)` on iOS and
   `MenuItem.setActionView(existingNativeButton)` on Android for text, generic
   buttons, named icon profiles, and standard icons whose resolved style or
   interaction contract needs the configured control. A default icon with an
   effective component theme must be evaluated after theme resolution.
3. Retain one item node ID. The item owns its private native control; it is not
   a second registered NativeNode or independently reconciled label subtree.
   Route the existing control events through that same ID, with no duplicate
   menu-item activation. Apple specifically states that a customView handles
   interactions itself rather than invoking the item's target/action.
4. Compatible label/style/callback changes update the retained control. Retain
   the item across a system/control mode change and retain compatible Dart
   Element/State. Replace an internal control only when its native class/profile
   requires it; do not rebuild it on callback-only updates or replay transient
   pressed/focus state. Android item reorder retains the previously accepted
   platform identity exception; control retention must be tested separately.
5. Expose one accessibility target per button, with existing role, label, enabled,
   selected and focus semantics. A custom control must not acquire a second
   focusable/clickable zero-sized wrapper. Removal uses existing event cleanup
   and retirement; no new route, sheet or navigation coordination.

Ownership analysis:

- Dart owns: immutable configuration, mounted label/resource projection, style
  and dependency resolution, semantic keys/order, callbacks, and requested
  size constraints. Ordinary standalone buttons retain Dart outer layout.
- Natively owns: projecting a complete button configuration into one hosted
  item, validating it atomically, reusing native fitting/construction, and
  connecting existing control events to the item ID.
- Native platform owns: outer toolbar placement and its available lane, title
  collision handling, internal button content layout, native feedback, focus,
  hit testing and accessibility. A custom action's content extent comes from
  native whole-control fitting within the lane, not Dart positions for its
  individual text/images.
- Platform requirement being satisfied: custom native controls have a different
  sizing and event owner from automatically generated system items. Android
  documents action views as replacing the generated menu element; UIKit
  explicitly delegates interaction to the customView.
- Why existing ownership is insufficient: the accepted system-item-only path
  cannot express existing button profiles, styles, combined titles and control
  events. A new synchronization guard would not supply those missing semantics.

Primary sources: Apple's
[customView initializer](https://developer.apple.com/documentation/uikit/uibarbuttonitem/init(customview:)),
Android's
[MenuItem.setActionView](https://developer.android.com/reference/android/view/MenuItem#setActionView(android.view.View)),
and [Toolbar placement contract](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar).
These establish the facilities, not proof that every configuration fits every bar.

### Fitting, constraints and compatibility contract

Keep items frameless in the Dart native tree: no SET_FRAME on an item or its
private control. Reuse the existing native whole-button fitter, configuration,
font/resource resolution and profile. Resolved minimum/maximum/fixed-size intent,
including density and tap-target effects, constrains the private control's native
intrinsic size. Omit unbounded maxima from transport. The generic Button obtains
its finite tight allocation from that fit; its standalone contract is unchanged.
UIKit retains outer placement, available space, visibility and overflow. Natively
does not assign combined widths, reserve title space or reject a complete bar for
capacity. Individual requested bounds do not guarantee simultaneous visibility or
full label/image containment in a crowded native bar. Existing native truncation
can apply; there is no font shrinking, rasterization or Natively overflow layout.

Android reuses the whole-control fitter and supplies finite Toolbar.LayoutParams
for actionView and explicit leading controls. This fixes the previously observed
zero-width action-view allocation without transferring body layout ownership.
Existing SHOW_AS_ACTION_ALWAYS remains: this task adds no Android overflow policy.
On either platform, a positive allocated frame alone is not proof of content
containment. Native toolbar geometry and hit regions remain platform-owned;
explicit oversized requests and unverified scaling configurations are not a
promise that every requested control remains visible and usable.

The owner-approved overflow adjustment below supersedes the earlier strict
aggregate-capacity proposal. Native menu representation is a primary-action
semantic adaptation, not preservation of a custom control's complete appearance
or interactions. No aggregate capacity-admission machinery is implemented.

Approved transport: retain mutation ABI 6 record layouts and existing item type
(`AppBarIconButton`, a historical wire name). Add an explicitly versioned
**hosted-button capability v1**, using the existing optional capability export
pattern: `natively_<platform>_app_bar_button_abi_version()`. Absent/unknown support
rejects the expanded configuration before mutation, naming the required host
rebuild; legacy icon-only actions need not require it. The version covers a
mode selector, full existing button property/event vocabulary and resolved size
constraints on that item. No new opcode or structural item children. Unbounded
maxima are represented by omitted bounds, not nonfinite wire numbers. Publish
the exact property table in FFI_ABI when implemented. FFI and development
transport must negotiate the same capability and apply the same validation;
unknown properties failing late in a host is not sufficient negotiation.
Existing standalone measurement record versions and feature minimums remain.

Phase A validates complete final configuration, parents, ordering and supported
constraints before changing live items. Sparse clearing must restore native
defaults. Publication, failed-build recovery and native readiness retain their
existing owners; this proposal adds no retry, timer, queue, epoch or replay.

### Interaction with existing iOS bar-item styling and groups

Keep `IOSBarItemStyle` for system-item styling and `IOSIconButtonStyle` for a
configured control. In both slots, the latter becomes a valid choice of control
mode; the sealed API still prevents supplying both. Explicit bar-item style
combined with control-only requirements must fail naming the conflict, rather
than silently choose one. Prominent glyph-color rejection, availability and
singleton rules remain; do not reinterpret a filled icon profile as prominence.

`actionGroups` continues to validate the complete ordered action-key partition
on both platforms, counting every action type. It configures UIKit's item
separators, not private control backgrounds. A custom control keeps its own
native background; grouping must not restyle it to resemble a system glass
item. Verify actual mixed-item UIKit behavior before promising a shared glass
capsule. Android continues ignoring iOS grouping appearance while preserving
all Android button profiles and layout. Grouping applies only to trailing
actions: leading is never included in an action-group partition. ADR-0041 continues to own explicit-leading precedence,
automatic back/up selection, sheet/nested-navigation scope and gesture behavior.
An explicit custom leading control never acquires automatic pop behavior.
Removing it restores the existing automatic or absent leading projection.
Moving a key between slots retains ADR-0041's lack of cross-slot identity promise.
No navigation coordination or scroll-chrome change is approved.

### Implementation and admission gates

1. Run the focused native fitting/grouping probes above; record geometry,
   hit regions and one accessibility target independently of Natively output.
   Report any result requiring a different ownership or constraint rule.
2. Extend scoped action inflation, existing mounted projection/configuration and
   native item validators. Add the negotiated capability and host-control mode,
   reusing configured controls, fitting and existing event routing. Keep the leading
   slot's placement distinct and generic Button's standalone contract unchanged.
3. Test every constructor in the inventory, mixed leading/actions, automatic/
   explicit/absent-leading transitions, rich runs and admitted wrappers, disabled/long-press-only semantics, state/focus/controller lifetime,
   callbacks, sparse label/style changes, keyed reorder/removal and retained
   item/control/Element identities. Test complete properties, not just the class
   whitelist. Verify full/incremental diff equivalence, no item frames, atomic
   invalid-batch rejection and older-host rejection through both transports.
4. Independently compare native fitting and constrained geometry with plain
   UIKit/MDC controls: standard and large bars' action-row heights, text scale,
   long labels, narrow width, RTL, clipping, spacing and hit targets. Re-run the
   existing standalone button checks. Flutter conformance covers constructor,
   style precedence, enabled and update semantics, not pixel equivalence.
5. Run affected widgets/framework/native-model/engine/FFI/natively suites and
   analysis, tool inventory checks, both iOS native suites (26.4 and 27.0), Android
   host tests, and representative real-input mixed-action flows on those
   simulators and Pixel_9_Pro_Fold. No physical iPhone use. Reuse valid unrelated
   scrolling evidence; do not change scrolling behavior.
6. Only after passing, update SUPPORTED_SURFACE and API_FIDELITY admission, the
   native-host/ABI specifications and task evidence with actual limits and
   counts. Keep Phase 15 open. No staging, commit or push is authorized here.

### Owner approval and remaining boundary

Owner, 2026-10-25: approved the two-mode native button hosting, constrained native
fitting and versioned hosting capability, expanded to both leading and actions.
Read ADR-0041 before implementation. Run focused native probes for both slots
before production changes, including narrow widths, RTL, text scaling, mixed
system/custom items, hit regions and accessibility. Resolve the prior Android
zero-width action by verified native fitting and placement. If those probes
require materially different ownership or architecture, return that specific
question for owner review before implementing it.

No arbitrary toolbar widgets, missing button families, overflow emulation,
navigation coordination, scrolling changes, staging, commits, pushes or Phase 15
completion are authorized. Current supported-surface admission remains unchanged
until implementation and validation pass.

### Executed native probe checkpoint — 2026-10-25

The owner approval above remains Accepted. Production implementation is paused
at admission gate 1, not admitted or completed.

[Executed evidence and full matrix](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/README.md):
56 mixed leading/actions configurations per runtime, seven existing construction
cases, narrow/wide widths, both directions and text scales 1/2. iOS 27.0 passes
112/112 control allocation/window-hit checks (1 test, 0 failures). iOS 26.4 passes
108/112: four narrow TextButton.icon trailing controls detach, producing 16
assertion failures. Android's explicitly fitted controls pass 112/112 visibility,
local-event and allocation checks (1 test, 0 failures) on Pixel_9_Pro_Fold. These
checks do not prove full public configuration support, ink containment or
accessibility-service interaction.

The iOS 26.4 narrow failure reproduces with independent public UIKit controls
and no title. Native group separation does not cure it. A flexible custom-view
wrapper with a 44–80 pt width range still fails; its observed fitting targets
are compressed/expanded sizes, not the actual remaining toolbar lane. The probe
80 pt cap is not a production fitting policy. No claim is made that every public
UIKit approach must fail.

### Focused fitting follow-up and proposed capacity policy — 2026-10-25

**Status: Superseded recommendation, not approved or implemented.** The owner
subsequently directed a narrow native-overflow integration check instead of
capacity-admission machinery; see the checkpoint below. Historical proposal follows.
The owner-approved two-mode mapping and
both-slot scope remain Accepted. This section replaces the earlier underspecified
suggestion to allocate/admit aggregate width; it does not approve an allocator.
Production implementation remains paused at the native-probe gate.

[Reproducible investigation, source, matrix, captures and real-input logs](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/fitting-followup.md)
cover independent UIKit and Natively-configured buttons, direct and wrapper
hosting, independent leading/trailing widths, Add/no Add, LTR/RTL and font 14/28.
The final package sample has 56 configurations / 112 controls per runtime.
These are observational tests: completion is not successful capacity admission.

On the 260-point iOS 26.4 wrapper fixture, combined leading/trailing widths of
200 points without Add and 144 points with Add keep both controls attached and
window-hittable; the next tested point detaches the trailing control. Each boundary
holds across independently varied leading widths 44/60/80/100. They are empirical
fixture results, not UIKit constants or production budgets. iOS 27.0 passes these
targeted boundaries but also loses trailing controls in larger natural-size cases.
Direct hosting does not establish a general cure. Public intrinsic/fitting sizes
and required individual constraints do not establish complete-bar capacity.

A separate plain-UIKit app provides an important limit: the narrow direct case
that appeared usable in the package fixture fails real input and settles with
UIKit ellipsis replacing Share. The wider 440-point comparison passes six
configurations and all 14 expected callbacks per runtime, including RTL and larger
text with Add. A detached control can retain positive bounds, and a hittable
small control can truncate its label. Neither is acceptable evidence of usable
complete hosting. No platform-wide impossibility follows from these failures.

Apple's [fitting contract](https://developer.apple.com/documentation/uikit/uiview/systemlayoutsizefitting(_:withhorizontalfittingpriority:verticalfittingpriority:))
computes an optimal per-view size; it does not change that view's size. A
[custom-view item](https://developer.apple.com/documentation/uikit/uibarbuttonitem/init(customview:))
leaves interaction to its control. Neither contract guarantees that all requested
custom and system items remain usable together in a navigation bar. The probe
found no verified public remaining-lane measurement; system-item accessibility
frames were zero in the package fixture and cannot supply a width budget.

#### Recommendation: strict native-capacity admission, not width allocation

This is a concrete proposed public policy, **not an implemented or proven
pre-publication measurement technique**:

1. **Inputs and available space.** Use the actual navigation bar's public bounds,
   safe-area/layout margins, effective direction, text-size traits and action-row
   height, plus the complete candidate item configuration. Include explicit or
   automatic leading, every trailing system/custom item, group separators and
   title. Use UIKit's placement of that complete configuration to establish
   capacity; do not subtract guessed system-item widths, reserve a guessed title
   lane or generalize the observed 200/144-point boundaries.
2. **Width assignment.** Each custom control requests its independently fitted
   native size, subject to its admitted explicit constraints. UIKit assigns outer
   placement and allocation. Natively does not divide a combined width budget,
   give the leading slot a priority over actions, or equalize control widths.
   System items retain native sizing. UIKit retains its existing title
   truncation/suppression behavior; this proposal adds no guaranteed title width.
   Automatic back controls retain ADR-0041's behavior; custom leading callbacks
   remain ordinary callbacks.
3. **Minimum, maximum and fixed requests.** Resolve the existing button's full
   configuration through its shared factory/fitter, intersecting explicit bounds
   with the action-row height. A fixed request is exact; minimum/maximum are
   bounds, not permission to shrink the font or image. Reject contradictory
   bounds or a result that cannot contain the admitted label/image and usable
   native hit region. With no explicit width, request native intrinsic fitting;
   there is no 80-point cap. This proposal does not add new label truncation or
   wrapping semantics. Existing explicitly admitted text semantics still apply.
4. **Cannot-fit outcome.** Reject the complete candidate before publication if
   any requested control is detached, outside its usable bar allocation,
   overlapping, not window-hittable, violates constraints, or loses admitted
   content. Name the slot/key, requested and actual dimensions, bar dimensions,
   direction, text scale and OS in the diagnostic. Do not silently drop controls,
   accept UIKit's observed ellipsis as a new Natively overflow feature, shrink
   fonts or publish a partially valid candidate. Recovery uses existing
   input-driven build-error semantics, not a queue, retry or navigation mechanism.
5. **Resize, RTL and scaling.** Refit and validate on each relevant configuration
   or environment change using current public geometry and traits. RTL changes
   UIKit placement, not item priority or semantic order. Text scaling changes
   native fitting input rather than lowering font size to make things fit. If an
   admitted bar becomes invalid after an environment change, report an explicit
   configuration failure; an old projection must not be represented as valid in
   the new environment. This deliberately favors explicit failure over an
   unapproved adaptation/overflow policy.
6. **Ownership and implementation proof gate.** Natively would add complete-bar
   capacity validation beyond the approved per-control fitting contract; UIKit
   would retain horizontal layout and interaction. This is additional admission
   responsibility, not a transfer of structural layout. A faithful, public,
   pre-publication validation method must first be established in the real hosting
   hierarchy. The package/app discrepancy shows that a detached toy bar is not
   an adequate oracle. Window-level hit testing, content containment and
   environment-change failure handling before invalid publication remain proof
   obligations. Do not introduce a hidden visible trial, new navigation rollback
   machinery or post-publication fallback to satisfy this proposal. If public
   facilities cannot meet that proof gate, return to owner review rather than
   silently implementing an allocator.

**Why existing fitting is insufficient:** the public per-control methods answer
what size a configured control wants; they do not promise that the complete
native bar will keep all those controls attached. Both independent UIKit and
Natively controls fail narrow compositions. The previous wrapper cap trades
content for bounds and therefore is not a general solution.

**Owner decision required:** approve or reject the strict cannot-fit policy and
additional complete-bar admission responsibility above, including failure after
resizing/scaling. Approval would authorize the narrow public admission-method
proof before production implementation, not imply that method already works.
Alternatively retain today's icon-only admission while investigating another
public native solution. A policy in which Natively assigns combined widths is a
separate layout-ownership proposal, not approved by this section.

No new production abstraction, ABI, navigation, inheritance, scrolling or public
surface change has been implemented. Full seven-constructor hosting and its
integration acceptance remain outstanding. Phase 15 remains open.


### Focused overflow integration checkpoint — 2026-10-25

The owner directed UIKit-owned overflow rather than machinery requiring all
buttons to remain simultaneously visible. The strict capacity-admission proposal
above is superseded, not approved. [Focused integration evidence](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/overflow-integration.md)
shows that an explicit fixed `UIBarButtonItemGroup.menuRepresentation` exposes
the custom action with current label, disabled/enabled state and callback on
iOS 26.4 and 27.0. Custom-view/item metadata alone did not suffice in the tested
26.4 case; no general platform impossibility is inferred.

Minimum hosting-contract adjustment: UIKit selects visible versus overflow
actions. Natively supplies the group's semantic menu action through existing
configuration and event paths, refreshing its label/image, enabled state and
current callback. Do not add combined-width allocation or capacity-admission
machinery solely to keep actions visible. A native menu entry uses UIKit menu
presentation; custom button backgrounds, multi-part label formatting and internal
layout do not carry into it. Equivalent long-press/focus behavior and the full
leading/grouping/constructor matrix remain implementation acceptance work, not
results of this narrow probe. Existing leading/back precedence is unchanged.

**Owner approval — 2026-10-25.** The owner approves this adjustment for both
`AppBar.leading` and `AppBar.actions`: UIKit owns toolbar visibility and overflow;
Natively supplies explicit `UIBarButtonItemGroup.menuRepresentation` using the
existing configuration and event paths. The strict aggregate capacity-admission
proposal is rejected. There is no combined-width allocator or requirement that
every control remain simultaneously visible. The earlier fitting observations
remain evidence, not production width limits.

Refresh the representation with the current semantic label, image, enabled state
and callback. Visible-control activation and menu activation are alternative
routes to the same current `onPressed` event, never two deliveries for one
activation. Menu presentation is native: it does not preserve custom backgrounds,
composed visual label layout, hover, focus, pressed-state feedback or long-press
gestures. Those interactions remain available on a visible configured control;
the overflow entry represents its primary action only. Do not claim full visual
or interaction equivalence between a control and its menu representation.

This approval authorizes the existing shared two-mode hosting implementation and
acceptance work, not a completed surface. Automatic leading/navigation behavior,
native structural ownership, scrolling and the mutation ABI remain unchanged.

### Implementation checkpoint — shared hosted buttons, 2026-10-25

The approved two-mode path is implemented for both slots through the existing
button configuration/factory, projection and event machinery. Button, TextButton,
TextButton.icon and all four IconButton constructors form the current validation
set. Existing mounted rich text, image-plus-label and component-wrapper projection
is reused; arbitrary toolbar widgets and missing button families remain outside
scope. A default system-representable IconButton keeps the system-item path.
Configured content/style/events select a native control. IOSBarItemStyle remains
system-item-only; combining it with control-only requirements fails explicitly.

Hosting capability v1 is an optional native export, carried separately from the
unchanged measurement wire record. Absent or unknown capability rejects expanded
hosting before mutation. The historical AppBarIconButton item type is reused;
items receive no Dart frame or structural label children. UIKit customView and
Android actionView/leading Toolbar child use existing native controls. Both hosts
validate complete configuration before mutation, retain compatible item/control
identity and route current callbacks. iOS custom controls have no bar-item target,
so visible control and native menu activation cannot both deliver one press.
Disabled controls expose disabled accessibility state as well as rejecting input.

UIKit groups receive explicit semantic menu representations whenever custom
controls participate. Labels/images, enabled/selected state and primary action
refresh with configuration/events; existing iOS grouping partitions still apply.
The representation does not carry long press, hover, focus, pressed transitions,
background or composed visual layout into the menu. Visible controls retain the
existing supported native interactions. Explicit leading remains a separate slot,
runs only its own callback, and restores implied navigation when removed.

Verification and remaining limits are recorded in the
[implementation evidence](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/implementation.md).
This is experimental hosting, not arbitrary content admission, identical Flutter
rendering, exhaustive text-scale/ink-containment proof or Phase 15 completion.

### Reopened acceptance — mixed item appearance, 2026-10-25

The owner reopened visual/behavioral acceptance. The earlier constructor matrix
establishes functional hosting only. [Focused reacceptance evidence](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/reacceptance.md)
confirms that putting a prominent system item in a multi-item UIKit group can
remove its fill. The corrected projection gives prominent and explicitly
nonsharing items singleton groups, preserving the requested native representation.
Removing the last custom control clears semantic menu groups before restoring
ordinary item projection. No capacity allocation, drawing, ABI or ownership
change is involved. Both full iOS suites and mixed real-input flows pass.

The default TextButton.icon still uses the standalone-style blue control and is
not visually accepted as the requested image-and-text toolbar default. A plain
title/image UIBarButtonItem omits visible text in the tested context, so it is
not a faithful replacement. A SwiftUI explicit Image+Text toolbar label retains
both; the image-only Button(title:systemImage:) result is not that reference.
Native configured glass controls demonstrate another appearance but not an exact
match to that default. Do not replace visible text with accessibility-only text,
flatten explicit variants, or hard-code a screenshot's colors.

The crowded Android ALWAYS-policy check also fails usable hit-region acceptance:
leading/action controls overlap and an action-center tap activates leading.
This is an open mapping/policy defect, not an inherent Android limitation. No
new overflow policy or aggregate capacity machinery is approved by this note.

### Accepted amendment — shared iOS button configuration

**Status: Accepted by owner, 2026-10-25: shared types, compatibility aliases and explicit-platform precedence.**
This amendment changes the public platform-style surface and its cross-family
mapping. It does not approve the IconButton/TextButton inheritance refactor.

Reuse the existing configuration, fitting, native factory, state-color and event
paths. Rename/generalize the configuration types rather than copying an icon
style class for each constructor:

- Shared `IOSButtonConfiguration` is the context configuration base;
  `IOSButtonStyle` is the configured-control branch, with the existing
  IOSIconButtonStyle fields and value equality. `IOSButtonAppearance` retains
  the existing native factories. No speculative extra styling properties.
- Button, TextButton and TextButton.icon gain optional `ios` using this contract;
  IconButton keeps its current `ios` parameter with the generalized type.
  Deprecated typedef aliases preserve current IOSIconButtonStyle,
  IOSIconButtonAppearance and IOSIconButtonConfiguration callers. Verify const
  constructor/type compatibility in tests before publishing the aliases.
- `IOSBarItemStyle.shared/standalone/prominent(fill:)` remains the system-item
  branch. It is admitted only when the requested content/style is representable
  by that item. A text/image configuration which would lose visible text must
  fail with a configured-control alternative, not silently discard content.
- All seven existing constructors are today's verification set, not a whitelist.
  Future compatible configurations use the same shared machinery. No missing
  button family or arbitrary toolbar widget is introduced.

Approved API direction:

```dart
TextButton.icon(
  onPressed: add,
  ios: const IOSButtonStyle(
    appearance: IOSButtonAppearance.prominentGlass,
    foregroundColor: Color(0xFFFFFFFF),
    backgroundColor: Color(0xFF00AF5A),
  ),
  icon: const Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus),
  label: const Text('Add'),
)

IconButton(
  onPressed: add,
  ios: const IOSBarItemStyle.prominent(fill: Color(0xFF00AF5A)),
  icon: const Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus),
)
```

#### Approved precedence and compatibility

Keep the accepted separation rather than silently changing existing callers:

1. Android continues its existing constructor/theme/local ButtonStyle resolution;
   valid iOS configuration is a foreign-platform no-op, with context validation.
2. On iOS without explicit `ios`, retain constructor variant, supported shared
   ButtonStyle/theme and content configuration. An otherwise unstyled hosted
   text/image button must select an appropriate native toolbar-context default;
   standalone defaults are not automatically the hosting default. Measurement
   and construction must use the same context/configuration.
3. On iOS with `IOSButtonStyle`, isolate shared geometry/background and other
   appearance fields. **C1, owner-approved 5 November 2026:** shared/local and
   component-theme `textStyle`, `foregroundColor`, and `iconColor` remain content
   inputs. Explicit child Text/Icon values retain precedence over shared values;
   explicit iOS foregroundColor retains precedence over both. Null/cleared content
   fields resolve the next applicable source/native default. An empty iOS style
   remains a platform appearance request, not a request to isolate content.
   Approval provenance and exact boundary: [C1](../tasks/ordinary_button_styling_2026-11-05/precedence-amendment.md),
   explicit owner reply “Approve C1”; this is not self-authored approval.
4. Supplied iOS symbolSize/symbolWeight override Icon.size/fontWeight.
   Supplied iOS foregroundColor overrides common foreground/content color and
   Icon.color for a configured control. Without it, explicit Icon.color remains
   the image color and admitted text/run color remains text content. Native state
   transformations and explicit state overrides keep their existing precedence.
   Do not erase rich-label styling silently: contradictory explicit per-run and
   whole-control color requests must be rejected if the factory cannot preserve
   the documented result. This conflict requires focused tests.
5. System prominent `fill` means the system item's fill tint, with system-chosen
   contrast. The existing glyph-color rejection stays specific to that branch.
   It is not a restriction on every UIKit configured control.

#### Native mapping and proof limits

Extend the shared UIButton.Configuration construction to configured text/image
and generic buttons where selected, rather than adding an AppBar-specific button
renderer. Preserve their variant, title runs, layout, sizing, events and retained
control identity. Explicit appearance requests choose the corresponding public
factory in either slot; no toolbar flattening may overwrite those requests.
Independent plain-UIKit references on iOS 26.4 and 27.0 establish the hosted
image-and-text default: a `.plain()` configuration with adaptive toolbar
foreground, without a second glass capsule. The host uses dynamic UIColor.label
for that otherwise unstyled configuration. UIKit retains native state feedback;
this does not replace explicit foreground or state-color requests.

On iOS 27.0 a configured prominentGlass UIButton can show green background,
white title and white symbol. Base foreground plus imageColorTransformer alone
did not establish that; the verified symbol-color path used public
[UIImage.withTintColor(_:renderingMode:)](https://developer.apple.com/documentation/uikit/uiimage/withtintcolor(_:renderingmode:))
with `.alwaysOriginal`. This is a live native image configuration, not custom
glass drawing. Focused native tests and real-input selections now verify explicit
foreground/background, state updates and clearing on iOS 26.4 and 27.0, with
representative leading/actions usage. This is not exhaustive per-factory or
large-text ink containment acceptance. Symbol identity, weight and point-size
semantics are unchanged.

Do not promise independent literal background colors for every factory: the
tested glass factory did not display the requested green baseBackgroundColor.
Unless an existing public native mapping is verified, reject explicit
appearance/background combinations which cannot honor the requested result.
Do not silently change glass to prominentGlass or paint a substitute background.
Likewise, explicit image/run colors with an incompatible factory are an actionable
unsupported combination, not values to drop. System-item-only requests cannot
carry configured-control background/insets/shape styling.

UIKit continues visibility/placement and native overflow. Semantic menu entries
keep their already approved appearance/interaction difference; configured-control
colors and composed label layout do not carry into a native menu entry.
Refreshing an already open menu's metadata/removal is not yet verified; existing
current callback routing does not itself prove live visual refresh.

#### Approval and implementation acceptance

The owner approved these shared types, compatibility aliases and precedence on
2026-10-25. Content measurement ABI v11 (mapping 9) admits the existing control-size,
appearance and corner fields for family 1 as well as family 2; record shape is
unchanged. Older hosts reject the expanded request explicitly. This extends the
approved shared configuration/factory/fitting boundary, without moving layout
ownership. Whole-control foreground overrides explicit image and text/run colors;
omit it to retain independent image and label colors.

Independent plain-UIKit references on iOS 26.4 and 27.0 verify `.plain()` hosted
image/title controls in light/dark appearance. A nil base foreground inherited
the resting toolbar color but reverted to the standalone blue accent when
highlighted. The unstyled plain hosted configuration therefore supplies dynamic
UIColor.label in every state, leaving UIKit to apply its normal feedback. Native
normal/highlighted/released tests and real held presses verify the correction on
both runtimes, including explicit override and clearing. Standalone defaults and
explicit factories/colors/state requests remain intact.

The owner approved Android native Toolbar IF_ROOM on 2026-10-25, superseding
the earlier ALWAYS/no-overflow policy for actions. The menu presenter owns
capacity and overflow; Natively does not allocate combined widths or implement
a menu system. Configured actions receive finite fitted dimensions. Natural-size
leading uses WRAP_CONTENT so Toolbar can constrain it beside its measured menu;
explicit sizes retain their finite fitting contract. Navigation behavior is
unchanged. Native overflow retains semantic labels, enabled state and current
primary callbacks, not custom backgrounds/composed visuals or long-press/hover
interactions. A real-input 320 dp Fold selection passes in LTR/RTL: distinct
callbacks, disabled entry, current callback replacement, no leading/action overlap
and no wrong-target activation.

Executed shared-style, press-state and Android results are recorded in the
[focused follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md).
Already-open menu metadata refresh/removal, comprehensive narrow/large-text ink
coverage and owner visual acceptance remain open.
No aggregate allocator, custom glass, font shrinking, new navigation coordination,
scrolling change or inheritance refactor is authorized. Phase 15 stays open.

### Owner approval — prominent configured toolbar buttons (2026-10-25)

The owner approves `IOSBarItemStyle.prominent(fill:)` on text and image-and-text
buttons in both AppBar.leading and AppBar.actions. Compatible icon-only requests
retain the system prominent bar item. Text-bearing requests use the existing
configured-button path and UIKit's prominentGlass factory; an explicit fill maps
to its native background, while an omitted fill keeps the native default (unless
an existing explicit background is supplied). The bar-item request selects the
appearance and its explicit fill overrides a shared background request. Existing
configured-button foreground precedence remains intact; the system prominent
item's glyph contrast restriction does not apply to configured controls.

The numeric iOS 26 availability gate applies before transport. Android ignores the
iOS presentation request. UIKit retains placement, interaction and overflow, with
the already accepted semantic-menu appearance difference. This extends the
existing configuration/fitting/event contract without new ABI, capacity admission,
interaction state or ownership. Identity and callbacks must survive plain/prominent
updates. Other system-only bar-item configurations are not newly admitted on text
buttons by this approval.

Android overflow represents only a primary activation. Its enabled state must be
`control enabled && current onPressed registered`, independently of a visible
control's long-press-only enabled state. Callback-only changes must refresh this
menu state without rebuilding the control. The existing validated event registry
is authoritative; no separate callback state is introduced.

Executed outcomes and limitations are retained in the
[two-button follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/two-button-followup.md).
Both native runtimes and scoped Dart/Android suites pass. Focused real-input
repeats pass; one earlier iOS 26.4 extra activation remains unexplained and is
not erased by those repeats. Owner visual acceptance and Phase 15 remain open.

#### Correction — configured prominence owns one background (2026-10-25)

The owner rejected the extra capsule around a prominent configured text button.
`sharesBackground = false` isolates an item but does not hide its own bar glass.
For configured prominentGlass/prominentClearGlass controls, set the existing
UIBarButtonItem's `hidesSharedBackground` to true; the UIButton supplies the native
prominent background. Keep that item in a singleton group because UIKit ignores
this property in multi-item groups. Clearing prominence restores the ordinary
bar background, without replacing the item or control. System prominent items
keep their own UIKit background unchanged.

This corrects the approved native representation, with no API, ABI, ownership,
capacity or rendering-path change. Apple's
[hidesSharedBackground contract](https://developer.apple.com/documentation/uikit/uibarbuttonitem/hidessharedbackground)
provides the native suppression; no glass is drawn or imitated by Natively.
The earlier settled captures are retained as pre-correction evidence, not visual
acceptance of the nested capsule.

#### Correction — native toolbar prominence and interaction (2026-10-25)

The owner requested native toolbar appearance and interaction after rejecting the
standalone prominent control treatment. Focused independent UIKit probes on
iOS 26.4 and 27.0 establish the public mapping: a content-only configured UIButton
custom view inside a UIBarButtonItem with `.style = .prominent`; the item's tint
receives the requested fill. UIKit supplies the toolbar background and its native
press deformation/neighbor interaction. This supersedes the preceding correction
for text-bearing `IOSBarItemStyle.prominent` requests only.

The configured content retains label composition, explicit foreground/symbol
colors, fonts, sizing, identity and event routing. With no explicit foreground,
use the prominent toolbar's observed white contrast treatment for both label and
template image; plain hosted actions retain adaptive `.label`. Leaving a plain
custom button's foreground unset reintroduces its standalone blue accent. Clearing
the bar request restores the ordinary hosted presentation without replacement.

Implementation clarification — 2026-10-26: resolve the missing image color as
well as the missing title foreground for text-bearing prominent content. A nil
template-image color otherwise inherits the bar's adaptive tint, producing a
black symbol beside white text in light appearance. Explicit image and text-only
colors remain independent; shared foreground retains its existing precedence.
The existing image-color and native state paths implement this policy, without
changing system icon-item hosting or standalone defaults. Live light → dark →
light transitions in both slots are verified on iOS 26.4 and 27.0; see the
[foreground follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/prominent-foreground-followup.md)
for rendered-ink regressions, pressed/disabled evidence and visual limitations.

Presentation-dimming clarification — 2026-10-26: hosted non-attributed titles
carry the resolved foreground in the existing native title-attribute transformer,
as their images already do. State palette overrides use the same resolver. A base
foreground alone allowed UIButton to substitute a tint-derived title independently
during sheet presentation. UIKit retains dimming and compositing ownership;
inherited system tint and explicit fills need not dim identically, and explicit
image/text colors need not have identical displayed RGB values. Independent UIKit
and same-mounted sheet cycles on iOS 26.4 and 27.0 establish these distinctions;
see the [presentation follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/presentation-dimming-followup.md).
No hosting-selection, public API or ownership change is introduced.

An explicit `IOSButtonStyle` glass/prominentGlass appearance remains a configured
control request: its native button factory owns that requested appearance, with
the bar background suppressed as previously verified. Do not silently rewrite
that explicit request. System icon-only prominent items remain unchanged.

Superseded — 2026-10-26: the preceding filled-background follow-up preserved
`IconButton.filled`'s standalone prominent-glass factory by hiding the toolbar
background. The owner rejected that capsule as a hosted default. Its captures
remain historical evidence, not accepted toolbar appearance.

#### Owner correction — contextual filled toolbar default (2026-10-26)

Approved by the owner: with no explicit iOS appearance, `IconButton.filled` in
either AppBar slot expresses its filled intent through the existing semantic
bar-prominence path. Resolve the effective toolbar style before selecting hosting.
Simple icon-only defaults and explicit prominence use the same system
UIBarButtonItem, including its native circular default geometry. Retain configured
content only for requested features that require it (such as sizing, styling or
secondary interactions), with plain/content-only UIButton configuration inside a
prominent UIBarButtonItem. UIKit owns the toolbar surface,
placement, press interaction and overflow. No nested glass or standalone capsule
is the default. The same iOS 26 numeric availability gate applies.

Explicit IOSButtonStyle appearances and IOSBarItemStyle requests take precedence.
Clearing an explicit appearance restores this contextual default. Other iOS button
fields, shared styles, foreground/symbol colors, background fill, secondary
interactions and configured identity remain effective through the existing path.
An explicit bar fill retains its existing precedence. Standalone filled controls
and Android Material profiles are unchanged. Ordinary, tonal and outlined defaults
are not promoted: their existing native mappings remain unchanged.

This is a contextual configuration mapping, not a new representation, background,
sizing, rendering or coordination mechanism. The earlier filled-background result
is superseded by the [hosting-consistency follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/filled-hosting-consistency.md).
The preceding report's simple-default configured selection and geometry claims
are superseded: implicit and explicit prominence select equivalent hosting.
These are agent visual checks, not owner acceptance.

This reuses the existing bar prominence property, configuration, fitting and event
paths. There is no public API, wire version, layout ownership, custom rendering,
interaction state or overflow change. UIKit remains the owner of toolbar placement,
background, native interaction and overflow. Verification and visual limitations
are recorded in the [toolbar-context follow-up evidence](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/toolbar-context-followup.md). Phase 15 remains open.

#### Owner approval — hosted IconButton constructor precedence (2026-10-26)

The [27 November issue #26 amendment](#approved-amendment--hosted-iconbutton-colours-2026-11-27)
supersedes this section's hosted `IOSButtonStyle` and system glyph-colour rules.

The owner approves every existing IconButton constructor (ordinary, filled,
filledTonal and outlined) in both AppBar slots with shared, standalone and
prominent IOSBarItemStyle requests. The constructor supplies the default;
an explicit iOS appearance overrides that default on iOS only. Android retains
its constructor profile and Android styling. These constructors are today's
validation inventory, not a permanent hosting whitelist.

An otherwise compatible icon uses the existing system bar item when an explicit
bar appearance replaces its constructor default. A button requiring configured
content or interactions retains the existing configured control: bar appearance
uses content-only plain configuration, with UIKit's bar item owning prominence
and fill. Explicit configured foreground and content remain effective; the
system prominent item's contrast restriction applies only to that representation.
Direct IOSButtonStyle remains an explicit configured-button request. Native
placement, overflow menu semantics, availability and navigation are unchanged.
No aggregate capacity allocation, ABI change or new interaction mechanism is
approved or required. Verification is recorded separately; this approval does
not complete AppBar visual acceptance or Phase 15.

#### Approved amendment — hosted IconButton colours (2026-11-27)

Approval came from the coordinating reviewer acting on the owner's delegated
authority. The [native comparison and public contract](../tasks/app_bar_icon_colors_2026-11-27.md)
establish the distinction between plain-item glyph tint and prominent fill.
Both AppBar IconButton slots require `IOSBarItemStyle` for explicit iOS
appearance. `IOSButtonStyle` remains available on body controls and on
admitted hosted text-bearing buttons.

Plain shared and standalone items support explicit symbol foreground.
Prominent items support independent foreground and fill. UIKit supplies the
native surface and retains its glyph contrast when no foreground is supplied.
An image-only system item with colour-only local style uses native prominence
for a background unless an explicit bar variant has priority. A filled
system item requires a singleton declared group. An explicit shared or
standalone style makes shared background fields Android-only. Body and Android
fitting, and existing hosted controls with geometry or secondary interaction
requirements, retain their existing owners.

iOS 26 and later transport an optional `buttonIOSBarForegroundColor` on a
prominent system item through app-bar-button capability 2. UIKit uses the
existing `buttonIconColor` item tint for the fill and a native original-rendered
symbol for the separate foreground. Version 1 requests without the new
property remain valid. An older OS receives the resolved foreground as
ordinary glyph tint, with the existing fill-as-tint fallback when foreground is
absent. Android receives its existing ButtonStyle properties.

#### Owner correction — native iOS AppBar IconButton identity (2026-11-29)

An IconButton in either iOS AppBar slot is a system image UIBarButtonItem.
This includes all four constructors, non-layout wrappers, local/component
styles and retained updates. The item has no custom view. UIKit determines
its surface, geometry, hit area, interaction and accessibility. Explicit
IOSBarItemStyle selects the bar appearance. Otherwise shared background can
request native prominence, filled defaults to prominent and tonal uses a
standalone plain item where the slot permits isolation. Outlined uses the
plain system appearance. Before iOS 26 the existing tint fallback applies.

Keep icon resource, glyph size and tint, enabled/selected state, the current
ordinary callback, and state-resolved glyph or fill from declared widget and
application-controlled state. UIKit owns transient press, hover and focus
feedback. Shared padding, bounds, border, shape, overlay, alignment, density
and control feedback configuration do not configure this item on iOS. They
retain their existing Android and body behavior. No new wire field or host
version is needed.

The 2 December toolbar artwork amendment below restores callback-controlled
menus and their passive composed artwork on matched hosts. This paragraph
records the original 29 November boundary.

An iOS AppBar IconButton that requests live composed content, a secondary
long-press/hover callback, explicit focus control or a callback-controlled
MenuAnchor fails with an actionable diagnostic before publication. Use an
Icon terminal for system artwork. The existing body controls and the
TextButton/TextButton.icon AppBar menu paths remain available. Direct
user-activated UIKit bar menus need an explicit declaration and cannot
substitute for MenuController's authorization and observed lifecycle.
Passive toolbar artwork is a separate follow-up. Do not implicitly snapshot
an existing live subtree.


Implementation checkpoint — 2026-10-26: the approved constructor precedence is
implemented using existing system/configured representations on both AppBar slots.
All four IconButton constructors are covered by Dart matrix and native input tests;
iOS 26.4/27.0 full native suites pass (158 tests, one skip each), as do the Fold
unit/input selections. Transaction-derived bar invalidation retains group/menu
identity during unrelated row batches without new persistent state. The deep
status-bar return blank interval remains reproduced even without toolbar replay,
and with system-only bars; this checkpoint changes no scrolling admission or
ownership. See [follow-up evidence and remaining limits](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/icon-variants-scroll-return-followup.md).


#### Owner approval — independent public button widgets (2026-10-26)

The owner approves removing `IconButton extends TextButton`: both public widgets
use NativeControl and the existing shared configured-button element, projection,
fitting, state and event paths. IconButton is consequently no longer assignable
to a TextButton variable. Its constructor surface and usable inherited members
remain available, including child, enabled, callbacks and the NativeControl
lifecycle hooks. No public universal button base, native representation, ABI,
layout or interaction ownership change is approved. Generic Button reuses the
same internal inputs directly rather than synthesizing a TextButton. Icon-only
content has an icon projection, without a fabricated empty Text label.

The separate grouping correction applies the already accepted singleton rule
to every effective isolated bar appearance, including prominent TextButton and
TextButton.icon. It does not restrict ordinary configured-button appearances or
change Android output. The seven current constructors remain the validation
inventory, not a future hosting whitelist. Phase 15 remains open.

Implementation checkpoint: the public widgets now independently extend
NativeControl. `_ConfiguredButtonElement` is the existing shared owner, renamed
from `_TextButtonElement`; its private, unmounted `_ButtonInputs` adapter reads
the actual public widget. Generic Button no longer constructs a TextButton, and
IconButton projects its actual selected icon without an empty Text Element.
Variant defaults and enabled rules remain explicit. Configuration, native fitting,
identity, state, events and transport ownership are unchanged.

The separate grouping regression is corrected through the effective hosted bar
style on every platform. Prominent text, image-and-text and generic buttons now
observe the existing singleton rule; configured prominent-glass appearance alone
does not imply an isolated bar-item request. The
[implementation report](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/public-button-separation.md)
records the failing-before tests, compatibility audit, focused native checks and
reused visual evidence. No new visual-acceptance or Phase 15 completion claim.

## Accepted amendment — complete public catalogue and UIKit direction (2026-11-04)

**Owner-approved scope:** expose every public UIKit-usable name in a reproducible
Apple SF Symbols catalogue baseline, including public aliases, directional and
localized variants and names with usage conditions. This supersedes the earlier
canonical/unrestricted-only admission rule, the fixed-pair admission gate in
“Proposed rule: direction resolved at selection”, and the proposed two-symbol
exception in `tasks/checkmark_bubble_2026-11-04`. Other decisions in this ADR,
including native sizing, availability errors and the experimental status, remain.

The catalogue baseline must be Apple's publicly distributed SF Symbols app,
identified by version, build, download URL and content digests. System metadata
alone does not establish that a name is public. Reconcile the app's published
name/availability inventory with aliases and any system supplements; account for
every candidate with admission or a precise exclusion. Missing public-release
availability or conflicting metadata requires explicit investigation, never an
invented minimum OS. A name being an alias, localized, directional or restricted
is not by itself an exclusion. Completeness means this identified inventory is
reconciled; it does not mean all entries exist on every supported device.

Dart owns explicit resource selection and the existing curated direction pair:
`arrowBackward` continues to select `arrow.left` / `arrow.right` from
`Icon.textDirection ?? Directionality`. Preserve those public identifiers and
availability facts. All other catalogue names travel unchanged. UIKit owns their
native rendering, localization and automatic direction adaptation. Explicit
`.rtl`, language/script and fixed-direction names retain UIKit's meaning; do not
rewrite them to a base name. A null fixed pair means native direction ownership,
not proof that the symbol is non-directional. `SFSymbol.directional` continues to
mean “has a Dart-selected fixed pair”, not “can adapt in UIKit”.

For native-owned names, Dart direction is not a promise to force one image form.
The native image and displaying container determine adaptation. The checkmark
probe on iOS 26.4 / 27.0 establishes that configured buttons/bar images can follow
native traits while label text attachments can follow the app/window direction
without following local label overrides. `semanticContentAttribute` alone is not
a uniform symbol-direction control. Per-icon Dart changes still retain identity
and update supported fixed pairs; they do not change bar traits or sibling order
to force native-owned symbols. No trait override, synthetic mirroring,
rasterization, replacement artwork or private API is introduced.

Technical availability and permission to use a symbol are separate. Preserve
Apple's symbol-specific usage conditions (including referent/non-modification
conditions), provenance and attribution with the catalogue and API documentation.
Admission grants no trademark or artwork licence. Only names, version facts and
condition annotations are retained; the OS supplies artwork. The existing native
resolver checks the recorded minimum and UIKit lookup. An unavailable selection
fails clearly through the existing measurement/mutation rejection and native log;
it does not crash deliberately, substitute another glyph or become a silent no-op.
Applications choose an available resource explicitly. No new fallback decision is
approved by this amendment.

Verification must independently reconcile the inventory, protect existing names,
exercise deterministic generation/import and check UIKit resolution across the
catalogue on available approved runtimes. Representative live-container visual
comparisons establish behavior classes, not every symbol's appearance. Preserve
provenance of the 112 checkmark-bubble comparisons and older fixed-arrow evidence.
Untested older releases remain metadata-only availability / visual evidence gaps.
Phase 15 remains open. No ABI, renderer, layout or interaction ownership change
beyond this bounded direction/admission policy is authorized.

### Configured AppBar glass ownership correction — 4 November 2026

The existing outer-background suppression and singleton grouping apply to
**all resolved glass factories**: glass, prominentGlass, clearGlass and
prominentClearGlass. Restricting suppression to the two prominent factories
left a redundant toolbar capsule around default configured menu buttons and
composed avatars. MenuAnchor does not change this policy. Plain content and
semantic filled toolbar prominence retain their bar-owned surfaces; decorative
avatar content and native button feedback remain intact. No public API, ABI or
new styling mechanism is introduced.

[Focused failing-before tests, real application input and matched UIKit references](../tasks/app_bar_native_menu_2026-11-03/implementation/ios-background-2026-11-04/README.md)
record the exact coverage and limitations.

### Accepted amendment C2 — independent native control sizing

Owner approved 7 November 2026 in the Chat/native-control-sizing task, explicitly
approving the revised contract in
[the sizing specification](../tasks/native_control_sizing_2026-11-07/README.md).
This is approval of that bounded contract, not approval of accessory hosting.

Standalone configured buttons admit local minimumSize, fixedSize, maximumSize,
visualDensity and tapTargetSize independently alongside IOSButtonStyle. Component
theme geometry remains isolated in that case. The three size bounds constrain
visible native fitting; tapTargetSize constrains only the separately allocated
interaction size. Parent maxima constrain both; parent minima may enlarge the
touch frame without enlarging explicitly fixed paint. Native content, appearance,
state colors, clearing and ordinary AppBar/hosted mappings keep their existing
precedence. Omitted geometry retains the existing default mapping.

TextField gains nullable tapTargetSize, explicitly a Natively extension absent
from Flutter 3.47.2. Null preserves existing fitting. Non-null separates native
line/padding decoration height from the parent-constrained interaction height;
padded requests a 48-unit floor and shrinkWrap requests none. The editor fills
its allotted width. No new editor, gesture recognizer, event replay or native
interaction owner is introduced. Existing native measurement owns line metrics.

Internal representation, fixed before production implementation:
- Reuse ConfiguredButtonMeasurementRequest unchanged for visible fitting.
  Existing configured-button layout retains the resulting visible Size and
  computes the parent-constrained interaction Size. Existing SET_PROPERTY double
  values buttonVisualInsetX/Y carry half of their nonnegative differences. They
  are live appearance inputs, never part of native intrinsic measurement.
- Reuse IntrinsicLeafLayoutNode with an optional interaction minimum and retained
  fittedHeight. Existing TextField publishes editorVisualHeight and adds the
  vertical difference to its existing native content padding. Existing native
  decoration planes/drawables paint that centered height inside the editor frame.
- Clearing removes these optional properties; native templates resolve zero
  insets/full decoration again. No opcode, measurement record, capability version,
  ABI layout, transport branch or native view type is added.
- UIKit uses UIBackgroundConfiguration.backgroundInsets plus contentInsets;
  Android MaterialButton uses its managed symmetric inset setters. Native views
  retain the entire touch/accessibility frame. Adjacent frames remain disjoint.

Bounded independent fitting evidence precedes implementation:
[UIKit results](../tasks/native_control_sizing_2026-11-07/evidence/native-fit/ios.json)
and [Material results](../tasks/native_control_sizing_2026-11-07/evidence/native-fit/android.json).
Both paint 32 inside a 48 native allocation. UIKit highlighting retains insets
and edge hit testing selects the correct adjacent native view. Material setters
rebuild their managed drawable on geometry changes (the button identity remains
owned by its existing host); do not claim drawable identity retention. Unchanged
insets must not be reapplied during unrelated updates.

C2 fitting verification amendment (7 November 2026): Android's existing Material
IconButton resource has horizontal background insets, independently of explicit
content padding. In the explicit standalone geometry path, `buttonVisualInsetX/Y`
are the total native background insets for the requested visible rectangle, not
additional resource margins. The parsed native configuration retains a private
`hasVisualSizing` bit derived from those properties' presence (including zero).
Omission restores ordinary resource defaults; hosted AppBar configurations do not
publish these properties. Content padding remains independent. UIKit's native
configuration is left untouched when both added insets are zero: materializing
zero background insets changes native glass fitting, as the independent scaled
UIButton comparison demonstrated. No transport record, public parameter or new
interaction owner is added by this representation detail.

## Retained toolbar artwork for callback-controlled menus — 2 December 2026

The accepted toolbar-menu restoration in [ADR-0047](0047-appbar-application-native-menus.md)
retains a real UIBarButtonItem in every IconButton slot. A passive composed
IconButton inside MenuAnchor reuses detached artwork layout, existing composed
symbol fitting and the native navigation artwork capture. The artwork paints
the authored child in its finite route viewport. UIKit receives only that
UIImage and continues to own fitting, style, activation and accessibility of
the toolbar item. Its customView stays nil, and artwork descendants have no
independent hit targets or accessibility focus.

The existing detached artwork descriptor associates index zero on the
system item with the passive source. The new association is gated by AppBar
button capability 3. The native host validates owner, exclusive passive source,
parentage and menu ownership before applying a batch. Existing tab artwork
retains its 24-point contract. Selection, enablement, toolbar background,
grouping and explicit styling continue through the existing item projection.
AppBar button capability 4 retains the same artwork association for the
item's direct UIKit menu under [ADR-0047](0047-appbar-application-native-menus.md).

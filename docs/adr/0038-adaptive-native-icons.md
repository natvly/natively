# ADR-0038: Explicit adaptive icons (Material on Android, SF Symbols on iOS)

- **Status:** Accepted for implementation (owner, 2026-10-21): explicit pairing,
  independent selections, admitted symbol weight and per-icon fixed-symbol
  selection. Subsequent owner approvals cover SF Symbols-only iOS icons and
  natural standalone symbol bounds through v6 record kind 2, and exposure of newer symbols with explicit availability errors. This accepts the implementation approach, **not** unverified
  cross-version behaviour. Directional-symbol behaviour is verified on iOS 26.4
  and 27.0; other versions, including iOS 16–25, remain an **open acceptance
  gate** (see RTL). The surface stays
  experimental until it is resolved or the owner accepts the limitation.
- **Date:** 2026-10-21 (revisions 2–4 the same day)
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
  /// For a symbol Apple designed to follow layout direction: the fixed symbol
  /// to render in each direction (see RTL). Both null otherwise.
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
  fixed symbol (see RTL), and Dart sends no mirror transform.
- **Button and bar-item icon (mutation properties):** `buttonIconTag` admits 3;
  new `buttonIconSymbol` (string, the direction-resolved name). For kind 3 the
  selector and code point are absent, `buttonIconFontWeight` carries the symbol
  weight, and `buttonIconMirror` must be false. The control's existing
  `textDirection` keeps its current meaning (title and layout); it does not
  steer the icon.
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

- **Admission:** public, unrestricted canonical names with recorded introduction
  versions; localized/alias and unverified directional entries stay excluded.
  The owner approved exposing symbols newer than the iOS 16 minimum. The
  original minimum-only admission policy is superseded by that decision.
- **Runtime:** the shared host resolver checks the actual OS version against
  metadata, then requires `UIImage(systemName:)` to succeed. Failure rejects the
  property or measurement request, with an actionable native log; never a
  Material glyph, another symbol, or empty-image fallback.

## Catalogue expansion (implemented 2026-10-21)

The owner approved exposing newer symbols with explicit availability errors.
The original three-symbol validation set has been expanded to **6,171 public
SF Symbols** and **8,825 pinned Flutter Material identities**. The selections
remain independent; no semantic pairing table exists.

### Reproducible inputs and generation

`tool/generate_sf_symbols.dart` generates the Dart catalogue, the native
availability table, and an exclusion report from the recorded public names and
version facts in `tool/icon_catalogues/sf_symbols.json`. The snapshot records the
source macOS build and SHA-256 of the four CoreGlyphs metadata inputs. Import is
an explicit `--import` operation on macOS. Normal generation and `--check` use
recorded inputs, so a CI OS update cannot silently change public API. No artwork,
font outlines, proprietary executable implementation, or restriction prose is
copied. The generated header carries the provenance hashes.

Dotted names become lowerCamelCase. Numeric starts use `symbol` (for example,
`0.circle` becomes `symbol0Circle`); Dart keywords `case` and `return` use
`symbolCase` and `symbolReturn`. Any other invalid identifier or collision fails
generation. Entries expose their Apple introduction version as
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

Ordinary canonical unrestricted names use the shared native symbol resource
path. No per-symbol renderer or UI test is introduced. **3,353 names are
excluded**, each with one or more reasons in
[the generated exclusion report](../../tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md):
restricted identities, aliases, localized forms, or unverified direction.
Direction screening includes names containing forward/backward, legacy-flippable
names, and base names with an explicit `.rtl` counterpart. The screening is
conservative; it does not assert that every excluded name necessarily mirrors.

`arrowBackward` remains the one curated direction entry. Its `arrow.left` and
`arrow.right` resources have direct fixed-variant rendering evidence on iOS
26.4 and 27.0, despite
being present in Apple's legacy-flippable list. They are internal transport
resources, not ordinary public entries. This is an explicit evidence-backed
exception to the earlier plan's requirement that curated variants be ordinary.
The iOS 16–25 acceptance gate remains open. No additional direction classes are
admitted by name-pattern inference.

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
- One native sweep resolved all **6,173** resources (6,171 public entries plus
  the fixed arrow variants) on iOS 27.0, comparing intrinsic geometry with direct
  UIKit configuration. Existing shared fitting, wire and RTL tests also pass.
- Pure version-boundary tests establish rejection before iOS 17 and acceptance
  at/after iOS 17 for a known iOS-17 symbol. They do **not** claim to run iOS 16.
- Prior hosted leaf/AppBar/IconButton evidence remains applicable to unchanged
  rendering and transport paths. Catalogue-specific checks are new evidence.

Apple's [SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)
identifies OS availability and usage restrictions. Restricted names are excluded;
no artwork is redistributed. The project's broader public-release licence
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

**iOS 16–25 remain unverified**, as do other untested releases, including iOS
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
- untested iOS versions, including iOS 16–25 (26.4 and 27.0 are verified).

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
   with runtime-only availability failure.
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
   an open acceptance gate, not a decision taken here.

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

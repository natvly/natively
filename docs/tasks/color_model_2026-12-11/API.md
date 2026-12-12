# Color API and fidelity audit

Status: implemented and delivered; Android source extensions are documented in\n[the subsequent task](../android_native_colors_2026-12-11/README.md).

Flutter source baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Read-only source paths:

- `engine/src/flutter/lib/ui/painting.dart`, Color and ColorSpace.
- `packages/flutter/lib/src/painting/colors.dart`, ColorSwatch.
- `packages/flutter/lib/src/material/colors.dart`, MaterialColor,
  MaterialAccentColor and every Colors constant/collection.

The starting implementation had one integer constructor and six constants.
Every audited member below is now implemented. The disposition word Admit
records the approved task scope; the final tests and native limits are in
README.md.

## Complete signature surface

This is a declaration-only signature listing; method bodies are intentionally
omitted. It is not executable framework implementation.

```dart
enum ColorSpace { sRGB, extendedSRGB, displayP3 }

class Color {
  const Color(int value);

  const Color.from({
    required double alpha,
    required double red,
    required double green,
    required double blue,
    ColorSpace colorSpace = ColorSpace.sRGB,
  });

  const Color.fromARGB(int a, int r, int g, int b);
  const Color.fromRGBO(int r, int g, int b, double opacity);

  const Color.iosSystem(IOSSystemColor color, {required Color fallback});

  double get a;
  double get r;
  double get g;
  double get b;
  ColorSpace get colorSpace;

  int get value;
  int get alpha;
  int get red;
  int get green;
  int get blue;
  double get opacity;

  int toARGB32();

  Color withValues({
    double? alpha,
    double? red,
    double? green,
    double? blue,
    ColorSpace? colorSpace,
  });

  Color withAlpha(int a);
  Color withOpacity(double opacity);
  Color withRed(int r);
  Color withGreen(int g);
  Color withBlue(int b);

  double computeLuminance();

  static Color? lerp(Color? x, Color? y, double t);
  static Color alphaBlend(Color foreground, Color background);
  static int getAlphaFromOpacity(double opacity);

  bool operator ==(Object other);
  int get hashCode;
  String toString();
}

class ColorSwatch<T> extends Color {
  const ColorSwatch(int primary, Map<T, Color> swatch);

  Color? operator [](T key);
  Iterable<T> get keys;

  static ColorSwatch<T>? lerp<T>(
    ColorSwatch<T>? a,
    ColorSwatch<T>? b,
    double t,
  );

  bool operator ==(Object other);
  int get hashCode;
  String toString();
}

class MaterialColor extends ColorSwatch<int> {
  const MaterialColor(int primary, Map<int, Color> swatch);

  Color get shade50;
  Color get shade100;
  Color get shade200;
  Color get shade300;
  Color get shade400;
  Color get shade500;
  Color get shade600;
  Color get shade700;
  Color get shade800;
  Color get shade900;
}

class MaterialAccentColor extends ColorSwatch<int> {
  const MaterialAccentColor(int primary, Map<int, Color> swatch);

  Color get shade100;
  Color get shade200;
  Color get shade400;
  Color get shade700;
}

// Widget-layer operation, exported through package:natively.
Future<Color> resolveColor(BuildContext context, Color color);
```

`Color.iosSystem`, `IOSSystemColor` and `resolveColor` are Natively extensions.
They do not belong to the pinned Flutter Color API. Object's inherited
`runtimeType` and `noSuchMethod` retain ordinary Dart semantics; no extra
framework API is needed for them.

## Every pinned constructor and property

| Baseline item | Disposition in this task |
| --- | --- |
| Color(int value) | Admit, preserve const spelling, interpret the lower 32 bits. Document the current implementation's previous unmasked equality difference. |
| Color.from alpha/red/green/blue/colorSpace | Admit every parameter; floating-point precision remains until an explicit conversion or native boundary. |
| Color.fromARGB a/r/g/b | Admit, lower-eight-bit channel semantics. |
| Color.fromRGBO r/g/b/opacity | Admit, integer RGB and floating alpha semantics. |
| a/r/g/b/colorSpace | Admit; adaptive inputs require a snapshot before access. |
| value/alpha/red/green/blue/opacity | Admit legacy spellings with documented quantization. Preserve the pinned deprecation guidance without leaving internal consumers dependent on these reads. |
| toARGB32 | Admit the pinned channel-packing behavior. This operation is not native gamut conversion. |
| withValues alpha/red/green/blue/colorSpace | Admit every field, component changes before requested space conversion. Adaptive operands stay adaptive. |
| withAlpha/withOpacity/withRed/withGreen/withBlue | Admit all; explicitly document the pinned eight-bit conversion and sRGB result. Native resolution happens before this calculation for an adaptive operand, without reading UI state in Dart. |
| computeLuminance | Admit. Ordinary sRGB conformance; extended/P3 behavior is an intentional extension requiring color-space-correct relative luminance, rather than pretending encoded P3 channels are sRGB. |
| lerp x/y/t | Admit nullable endpoints and finite extrapolation. Preserve supported sRGB/P3 reference behavior. Extended-sRGB operation is an intentional extension; no fake zero or arbitrary fallback. |
| alphaBlend foreground/background | Admit source-over composition. Define mixed-space conversion explicitly; the pinned implementation asserts equal spaces and excludes extended sRGB. |
| getAlphaFromOpacity opacity | Admit finite clamping/rounding. |
| equality/hash/toString | Admit; numerical identity includes color space. Adaptive identity describes source, fallback and operations, never the current appearance. Hashes remain stable. |
| ColorSpace.sRGB/extendedSRGB/displayP3 | Admit all three. Display gamut support of a component is separate from value representation. |
| ColorSwatch primary/swatch | Admit constructor and lookup surface. Immutable-use rules, structural equality and consistent hashing must be verified independently. |
| ColorSwatch operator[]/keys/lerp/equality/hash/toString | Admit all public members, including lerp rather than only shade lookup. |
| MaterialColor primary/swatch/shade50..shade900 | Admit constructor and all ten getters. |
| MaterialAccentColor primary/swatch/shade100/200/400/700 | Admit constructor and all four getters. |
| Colors constructor | No public constructor in the baseline; preserve a static namespace. |

No constructor parameter in these touched baseline types is left unclassified.
Separate HSVColor, HSLColor, ColorProperty and image color-space APIs are not
constructors or methods on these types and are not silently claimed by this
task. No rendering/diagnostics subsystem is added to complete a value class.

## Numeric rules requiring independent fixtures

- Colors are unpremultiplied component values with a color-space identifier.
- `withValues(colorSpace: ...)` performs an actual transform; it does not relabel
  unchanged components.
- Conversion uses documented RGB primaries, white point and transfer functions.
  UIKit/Core Graphics and Android ColorSpace provide independent checks.
- Native sRGB-only setters receive converted sRGB, then rounded/clamped ARGB.
  They never receive packed P3 components mislabeled as sRGB.
- `toARGB32()` remains an explicitly lossy component pack for reference
  compatibility. Call space conversion first when storing an sRGB color.
- Extended components remain finite and may be outside the nominal RGB interval.
  Invalid nonfinite components fail clearly; no fabricated geometry or colors.
- Mixed-space arithmetic must select a documented common space. Proposed policy:
  extended sRGB when either operand is extended, otherwise Display P3 when either
  is P3, otherwise sRGB. This choice and extended interpolation range handling
  are tested intentional extensions, not unqualified Flutter equivalence.
- Relative luminance uses the linear-light Y contribution of the declared color
  space. Extended values may produce values outside the ordinary SDR interval;
  they must not be hidden behind an invented clamp.

## Complete Colors namespace

Every entry below is admitted to the palette work. Values and shade tables come
from the exact pinned source and require an independent fixture manifest. Include
all actual shade-map keys, including grey's extra 350 and 850 entries, rather than
assuming every swatch has only the ten named getters.

```dart
abstract final class Colors {
  static const Color transparent;
  static const Color black;
  static const Color black87;
  static const Color black54;
  static const Color black45;
  static const Color black38;
  static const Color black26;
  static const Color black12;

  static const Color white;
  static const Color white70;
  static const Color white60;
  static const Color white54;
  static const Color white38;
  static const Color white30;
  static const Color white24;
  static const Color white12;
  static const Color white10;

  static const MaterialColor red;
  static const MaterialColor pink;
  static const MaterialColor purple;
  static const MaterialColor deepPurple;
  static const MaterialColor indigo;
  static const MaterialColor blue;
  static const MaterialColor lightBlue;
  static const MaterialColor cyan;
  static const MaterialColor teal;
  static const MaterialColor green;
  static const MaterialColor lightGreen;
  static const MaterialColor lime;
  static const MaterialColor yellow;
  static const MaterialColor amber;
  static const MaterialColor orange;
  static const MaterialColor deepOrange;
  static const MaterialColor brown;
  static const MaterialColor grey;
  static const MaterialColor blueGrey;

  static const MaterialAccentColor redAccent;
  static const MaterialAccentColor pinkAccent;
  static const MaterialAccentColor purpleAccent;
  static const MaterialAccentColor deepPurpleAccent;
  static const MaterialAccentColor indigoAccent;
  static const MaterialAccentColor blueAccent;
  static const MaterialAccentColor lightBlueAccent;
  static const MaterialAccentColor cyanAccent;
  static const MaterialAccentColor tealAccent;
  static const MaterialAccentColor greenAccent;
  static const MaterialAccentColor lightGreenAccent;
  static const MaterialAccentColor limeAccent;
  static const MaterialAccentColor yellowAccent;
  static const MaterialAccentColor amberAccent;
  static const MaterialAccentColor orangeAccent;
  static const MaterialAccentColor deepOrangeAccent;

  static const List<MaterialColor> primaries;
  static const List<MaterialAccentColor> accents;
}
```

Material shades are fixed palette data. They are not substitutes for Android's
dynamic Material 3 ColorScheme or UIKit's semantic UIColor objects.

## Complete current UIKit named-color catalog

The public UIKit 27.1 SDK's UIColor and UIInterface headers were inspected.
The following current fixed and system entries are included in the implemented
catalog. All exist by iOS 15, below the existing iOS 16 host minimum.
Public header inspection is contract evidence, not runtime verification.

```dart
enum IOSSystemColor {
  black, darkGray, lightGray, white, gray,
  red, green, blue, cyan, yellow, magenta, orange, purple, brown, clear,

  systemRed, systemGreen, systemBlue, systemOrange, systemYellow,
  systemPink, systemPurple, systemTeal, systemIndigo, systemBrown,
  systemMint, systemCyan,

  systemGray, systemGray2, systemGray3, systemGray4, systemGray5, systemGray6,

  tintColor,
  label, secondaryLabel, tertiaryLabel, quaternaryLabel,
  link, placeholderText,
  separator, opaqueSeparator,

  systemBackground, secondarySystemBackground, tertiarySystemBackground,
  systemGroupedBackground, secondarySystemGroupedBackground,
  tertiarySystemGroupedBackground,

  systemFill, secondarySystemFill, tertiarySystemFill, quaternarySystemFill,
  lightText, darkText,
}
```

The fixed UIKit red/green/blue entries remain different from the Material
`Colors` defaults. `lightText`/`darkText` are native nonadaptive colors, despite
being accessed through the same deferred native-color declaration.

### Older/deprecated and separate UIColor capabilities

- `groupTableViewBackground` is the deprecated native alias of
  `systemGroupedBackground`; document the replacement instead of a new name.
- Deprecated pattern backgrounds (`viewFlipsideBackground`,
  `scrollViewTexturedBackground`, `underPageBackground`) are not scalar RGB colors.
  They belong to a pattern/image API, not a pretend numeric Color value.
- Asset-named colors, arbitrary Dart dynamic-provider callbacks, UIColor
  prominence and HDR exposure/headroom are separate APIs. This task does not
  imply their admission merely by adding Display P3 and system-color names.

### View-relative tint requires a specific mapping

The native probe verified direct inherited tint and UIKit's native alpha
operation. A custom dynamic provider deriving from tint and assigned back to
that tint recursed in UIKit. The implementation therefore uses the genuine
withAlphaComponent operation for alpha-only withValues and diagnoses other
self-referential tint assignments before native effects. Foreground/background consumers and explicit
snapshots use the actual selected view traits. No hardcoded default blue or
guessed parent tint is a fallback.

## Adaptive values and snapshots

All color-producing operations build immutable deferred transformations when
any operand is unresolved. UIKit evaluates them from current native source
colors; Android evaluates their explicitly declared fallbacks. No dynamic
provider synchronously calls Dart.

Reading a/r/g/b, colorSpace, legacy channel values, value, opacity,
toARGB32 or computeLuminance from an unresolved declaration fails with guidance
to call `resolveColor`. This is the owner's explicit snapshot contract, not a
silent light-mode or fallback value. Equality/hash/string diagnostics do not
need resolution.

`resolveColor` takes the nearest committed native ancestor's environment from
the supplied mounted context. A snapshot resolves semantic values in that
environment; it does not sample rendered pixels or promise a different
component's private state. Numeric colors return their existing value. Android
uses the developer fallback without guessing an iOS-to-Material mapping.

Component-specific clipping to a supported color space remains separate from
semantic resolution. A snapshot can still be Display P3 even when a particular
integer-only native setter subsequently needs sRGB conversion.

Seed algorithms that consume numeric channels, such as
`ColorScheme.fromSeed`, need a resolved seed. Supplying an adaptive seed does
not authorize a hidden native read or a second native tonal-palette algorithm.
Explicit ColorScheme roles can retain adaptive color declarations.

## Independent evidence

The exact pinned source supplied executable numeric arithmetic and full palette
fixtures. UIKit and Android conversion references, local trait/CGColor tests,
shared wire tests and actual public light/dark fixtures verify the native
mappings independently. README.md records results, paired-host availability,
self-referential tint constraints and checks not exercised. No full Flutter
engine oracle or physical wide-gamut output is claimed.

Primary references:

- [Flutter pinned Color source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/engine/src/flutter/lib/ui/painting.dart)
- [Flutter pinned swatch source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/painting/colors.dart)
- [Flutter pinned palette source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/colors.dart)
- [Apple UI element colors](https://developer.apple.com/documentation/uikit/ui-element-colors)
- [Apple standard colors](https://developer.apple.com/documentation/uikit/standard-colors)
- [Apple dynamic UIColor provider](https://developer.apple.com/documentation/uikit/uicolor/init(dynamicprovider:))
- [Android ColorSpace](https://developer.android.com/reference/android/graphics/ColorSpace)

# Colors and native iOS system colors

`Color` retains floating-point, unpremultiplied alpha/red/green/blue components.
The short getters `a`, `r`, `g`, and `b` are the modern Flutter names. Alpha is
between zero and one; RGB components belong to `colorSpace`. Constructors and
operations do not read a device, theme, or native view.

```dart
const orange = Color(0xFFFF9000);
const precise = Color.from(
  alpha: 0.8,
  red: 1.0,
  green: 0.2,
  blue: 0.1,
  colorSpace: ColorSpace.displayP3,
);

final translucent = precise.withValues(alpha: 0.4);
final srgb = precise.withValues(colorSpace: ColorSpace.sRGB);
```

The spaces are `sRGB`, `extendedSRGB`, and `displayP3`. Extended sRGB permits RGB
components outside zero through one. Conversion uses the declared primaries and
transfer function; changing a color-space tag alone would be incorrect.
`withValues` replaces components in the existing space before converting.

`toARGB32()` rounds and clamps the existing channels into `0xAARRGGBB`; it does
**not** convert their gamut. Convert explicitly first when an sRGB integer is
needed. Native projection automatically converts when a native setter accepts
only sRGB, without changing the original Dart color. Android text, spans, tint
selectors and Material state lists use those integer setters. Android native
wide-gamut paint/shader overloads are used where available, with sRGB conversion
on older or range-limited native boundaries. A wide-gamut value cannot make a
display support a wider gamut.

## Native iOS colors

```dart
const label = Color.iosSystem(
  IOSSystemColor.label,
  fallback: Color(0xFF102030),
);

final quietLabel = label.withValues(alpha: 0.5);
final blended = Color.alphaBlend(quietLabel, Colors.white);
```

On iOS, this uses the actual named UIKit color and the destination's native
traits, including appearance and contrast. It does not look up a hardcoded
light/dark palette. Android uses the required developer-supplied `fallback`;
Natively does not guess a Material equivalent. An adaptive fallback is evaluated
through its own declared Android fallbacks.

`IOSSystemColor` includes UIKit's basic colors, system hues, six system grays,
label/link/placeholder/separator colors, background and grouped-background
levels, fills, light/dark text, and inherited `tintColor`. These public UIKit
colors are available below Natively's iOS 16 minimum.

Color-producing replacements, interpolation, alpha changes and source-over
blends retain adaptive operands. UIKit resolves them locally; Dart does not
replay frozen colors when native traits change. CGColor consumers refresh their
existing paint layers through their owning native view's trait callbacks.

`IOSSystemColor.tintColor` means the actual inherited UIKit tint. Its alpha-only
`withValues` changes use UIKit's native `withAlphaComponent`. A different
transformation cannot define the same view tint it resolves from: that creates
a self-reference. Button and theme tint destinations diagnose that request;
use another source role or an explicit numeric snapshot. This does not restrict
using the transformed color as ordinary foreground/background paint.

## Explicit numeric snapshots

An adaptive declaration has no single numeric value. Reading `a/r/g/b`,
`colorSpace`, legacy component getters, `value`, `opacity`, `toARGB32`, or
`computeLuminance` requires an explicit snapshot:

```dart
final snapshot = await resolveColor(context, label);
final packed = snapshot.toARGB32();
final luminance = snapshot.computeLuminance();
```

The operation runs on the ordinary event loop outside build/layout/commit and
uses the nearest committed native ancestor of the supplied mounted context.
A removed or uncommitted target fails clearly. It creates no hidden view and
performs no intrinsic measurement. The snapshot stays fixed; `label` remains
adaptive. Numeric input is returned directly, and Android evaluates the authored
fallback without a UIKit query. Numeric-only algorithms such as
`ColorScheme.fromSeed` also need a snapshot when their source is adaptive.

Legacy paired iOS hosts cannot understand native semantic declarations: rebuild
the native host to gain color capability 1. Older hosts still receive converted
sRGB numeric colors. Dart hot reload does not load new Swift/Kotlin native code.

## Material palettes and compatibility

`Colors` includes the complete pinned Material palette, `primaries`, `accents`,
`ColorSwatch<T>`, `MaterialColor`, and `MaterialAccentColor`. For example,
`Colors.red.shade500`, `Colors.blue[100]`, and `Colors.redAccent.shade200`.

`Colors.red`, `Colors.green`, and `Colors.blue` now have standard Material values
`0xFFF44336`, `0xFF4CAF50`, and `0xFF2196F3`. Use explicit `Color` literals when
pure RGB is intended. Swatch equality preserves the pinned runtime-type and map
semantics, so a swatch is not equal to an ordinary `Color` merely because their
primary values match. Use immutable maps when constructing const swatches.

The legacy integer channels, `withAlpha/Red/Green/Blue`, and `withOpacity` retain
the pinned eight-bit quantization behavior. Prefer `withValues` for precise
floating-point changes. `Color.lerp` and `Color.alphaBlend` convert operands to
a common space. Extended interpolation and mixed-space blending are deliberate
Natively extensions; numeric sRGB arithmetic is checked against the pinned
Flutter 3.47.2 source. Color-space conversion uses the higher-precision CSS Color
4 matrices and native reference checks rather than copying rounded matrix
constants. Adaptive getters intentionally differ from Flutter's numeric fields.

## Android native colors

See [the complete Android API, fallbacks and snapshots](android_colors.md).

# Native and numeric colors

Use `Color` for precise numeric values or an adaptive native color declaration.
Import `package:natively/natively.dart`. These native constructors are Natively
extensions, not Flutter APIs.

## Choose the native source

Android OS resources, Android native theme attributes and UIKit colors have
separate owners. An OS color does not become the app's brand color. Reading a
native theme attribute does not enable wallpaper colors or change the app accent.

```dart
const background = Color.androidSystem(
  AndroidSystemColor.surface,
  fallback: Color.iosSystem(
    IOSSystemColor.systemBackground,
    fallback: Color(0xFFFFFFFF),
  ),
);

const foreground = Color.androidTheme(
  AndroidThemeColor.onSurface,
  fallback: Color.iosSystem(
    IOSSystemColor.label,
    fallback: Color(0xFF102030),
  ),
);

const accentShade = Color.androidPalette(
  AndroidSystemPalette.accent1,
  AndroidSystemShade.shade500,
  fallback: Color(0xFF6750A4),
);
```

`androidSystem` reads a public `android.R.color.system_*` role. Its optional
`appearance` defaults to `AndroidColorAppearance.system`, following the
consuming native context. `light` and `dark` request that resource variant
without changing the app's appearance. Roles without appearance variants keep
their native resource behavior.

`androidPalette` reads the exact OS palette resource: `accent1` and `shade500`
mean `system_accent1_500`. Shade names are Android suffixes, not Material swatch
keys or a promise of a particular hue. Accent/neutral palettes start at API31;
the error palette starts at API35. New fixed-role appearance variants, error\nkey colors and Wear dim resources include API37.2 additions; older releases\nuse an available original fixed resource or the authored fallback.

`androidTheme` reads the actual destination's native Android theme, including
native overlays. For example, `primaryContainer` reads `colorPrimaryContainer`,
`textPrimary` reads `android:textColorPrimary`, and `background` reads
`android:colorBackground`. This is not a lookup in Dart `ThemeData.colorScheme`.
Use `Theme.colorSchemeOf(context)` when you want the Dart scheme value.
Natively does not write these native attributes to evaluate a declaration, so
using native primary in a Dart color role does not create a self-reference.

## Fallbacks and availability

Each Android constructor requires `fallback`. iOS selects it; Android selects
it when the requested public resource or theme attribute does not exist.
A fallback can be a genuine adaptive UIKit color. Conversely, Android selects
the authored fallback of `Color.iosSystem`. Nested declarations are immutable;
only the source belonging to the current platform is evaluated.

Most OS semantic resources start at API34; some roles require API35 or a newer
runtime. Wear-specific dim roles are not approximated on phones. New public
resource variants are resolved only when actually present. Deprecated Android
background/surface-variant/tint resources retain their native meaning; prefer
surface/container roles for new code. No palette or missing role is synthesized.

Android paired hosts need color capability2 for Android-native declarations.
Older paired hosts report a rebuild diagnostic before mutation. This differs
from a missing OS resource, which uses `fallback`. UIKit-native fallbacks use
existing color capability1; no UIKit host upgrade is needed for this extension.

## Keep transformations adaptive

```dart
final translucent = foreground.withValues(alpha: 0.5);
final blended = Color.lerp(foreground, background, 0.25)!;
final over = Color.alphaBlend(translucent, background);
```

These declarations retain their native operands and update with native resource
and configuration changes. Native controls keep ownership of enabled, pressed,
focused and selected states. A native stateful attribute supplies its native
state list on destinations accepting one; a scalar-only setter uses its native
resolved value. Natively does not add a universal state machine to Color.

Mounted configuration and resource changes repaint existing controls without
replacing their editor contents, actions or scroll position. Android must
actually deliver the configuration/resource change to the host: generated apps
already forward it. On Android16+, `assetsPaths` configuration handling permits
in-place overlay/palette changes; older Android can recreate the Activity.
This API does not override Android's Activity lifecycle.

## Read an explicit snapshot

```dart
final snapshot = await resolveColor(context, foreground);
final packed = snapshot.toARGB32(); // 0xAARRGGBB
final red = snapshot.r;
```

A snapshot uses the nearest committed native ancestor of an active mounted
context and a native state list's default state. It stays fixed; the original
declaration stays adaptive. Calling `.a`, `.r`, `.g`, `.b`, `.colorSpace`, packed
integer getters or luminance on an unresolved declaration reports a clear
snapshot requirement. No color query participates in structural layout.

## Floating-point and wide-gamut values

```dart
const vivid = Color.from(
  alpha: 0.8,
  red: 1,
  green: 0.2,
  blue: 0.1,
  colorSpace: ColorSpace.displayP3,
);

final srgb = vivid.withValues(colorSpace: ColorSpace.sRGB);
```

Spaces are sRGB, extendedSRGB and displayP3. Native boundaries convert
colors for integer-only setters automatically. `toARGB32()` itself packs the
current components; it does not convert P3 to sRGB. Use `withValues(colorSpace:)`
first when explicitly storing an sRGB integer.

## Complete Android catalog

All enum values below are public. The deprecated Material variants remain
available because they are real native attributes. Component `container*` roles
can be undefined outside their native component overlay, in which case the
authored fallback applies.

```dart
/// Selects native Android light/dark resources without changing app appearance.
enum AndroidColorAppearance { system, light, dark }

/// Android OS semantic resources. Missing resources use the supplied fallback.
enum AndroidSystemColor {
  primary,
  onPrimary,
  primaryContainer,
  onPrimaryContainer,
  primaryFixed,
  primaryFixedDim,
  onPrimaryFixed,
  onPrimaryFixedVariant,
  primaryDim,
  secondary,
  onSecondary,
  secondaryContainer,
  onSecondaryContainer,
  secondaryFixed,
  secondaryFixedDim,
  onSecondaryFixed,
  onSecondaryFixedVariant,
  secondaryDim,
  tertiary,
  onTertiary,
  tertiaryContainer,
  onTertiaryContainer,
  tertiaryFixed,
  tertiaryFixedDim,
  onTertiaryFixed,
  onTertiaryFixedVariant,
  tertiaryDim,
  error,
  onError,
  errorContainer,
  onErrorContainer,
  errorDim,
  surface,
  onSurface,
  surfaceVariant,
  onSurfaceVariant,
  surfaceDim,
  surfaceBright,
  surfaceContainerLowest,
  surfaceContainerLow,
  surfaceContainer,
  surfaceContainerHigh,
  surfaceContainerHighest,
  surfaceTint,
  surfaceDisabled,
  onSurfaceDisabled,
  inverseSurface,
  inverseOnSurface,
  inversePrimary,
  outline,
  outlineVariant,
  outlineDisabled,
  shadow,
  scrim,
  controlNormal,
  controlActivated,
  controlHighlight,
  paletteKeyPrimary,
  paletteKeySecondary,
  paletteKeyTertiary,
  paletteKeyNeutral,
  paletteKeyNeutralVariant,
  paletteKeyError,
  background,
  onBackground,
}

/// Android OS palette families, independent of the app Material theme.
enum AndroidSystemPalette {
  accent1,
  accent2,
  accent3,
  neutral1,
  neutral2,
  error,
}

/// Exact Android resource suffixes, from white (0) toward black (1000).
enum AndroidSystemShade {
  shade0,
  shade10,
  shade50,
  shade100,
  shade200,
  shade300,
  shade400,
  shade500,
  shade600,
  shade700,
  shade800,
  shade900,
  shade1000,
}

/// Native Android/Material theme color attributes, including local overlays.
enum AndroidThemeColor {
  primary,
  onPrimary,
  primaryContainer,
  onPrimaryContainer,
  primaryFixed,
  primaryFixedDim,
  onPrimaryFixed,
  onPrimaryFixedVariant,
  primaryInverse,
  primaryVariant,
  secondary,
  onSecondary,
  secondaryContainer,
  onSecondaryContainer,
  secondaryFixed,
  secondaryFixedDim,
  onSecondaryFixed,
  onSecondaryFixedVariant,
  secondaryVariant,
  tertiary,
  onTertiary,
  tertiaryContainer,
  onTertiaryContainer,
  tertiaryFixed,
  tertiaryFixedDim,
  onTertiaryFixed,
  onTertiaryFixedVariant,
  error,
  onError,
  errorContainer,
  onErrorContainer,
  background,
  onBackground,
  surface,
  onSurface,
  surfaceVariant,
  onSurfaceVariant,
  surfaceInverse,
  onSurfaceInverse,
  surfaceBright,
  surfaceDim,
  surfaceContainerLowest,
  surfaceContainerLow,
  surfaceContainer,
  surfaceContainerHigh,
  surfaceContainerHighest,
  outline,
  outlineVariant,
  primarySurface,
  onPrimarySurface,
  container,
  containerChecked,
  containerUnchecked,
  onContainer,
  onContainerChecked,
  onContainerUnchecked,
  accent,
  foreground,
  foregroundInverse,
  textPrimary,
  textSecondary,
  textTertiary,
  textPrimaryInverse,
  textSecondaryInverse,
  textTertiaryInverse,
  textHint,
  textHintInverse,
  textLink,
  textHighlight,
  controlNormal,
  controlActivated,
  controlHighlight,
  buttonNormal,
  switchThumbNormal,
}


```

## Native references

- [Android color resources](https://developer.android.com/reference/android/R.color)
- [Android dynamic color](https://source.android.com/docs/core/display/dynamic-color)
- [Material 1.14 color attributes](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/color/res/values/attrs.xml)

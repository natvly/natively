part of 'color.dart';

/// Selects native Android light/dark resources without changing app appearance.
enum AndroidColorAppearance { system, light, dark }

/// Android OS semantic resources. Missing resources use the supplied fallback.
enum AndroidSystemColor {
  /// Android `system_primary` resource family (API34+); missing resources use fallback.
  primary,

  /// Android `system_on_primary` resource family (API34+); missing resources use fallback.
  onPrimary,

  /// Android `system_primary_container` resource family (API34+); missing resources use fallback.
  primaryContainer,

  /// Android `system_on_primary_container` resource family (API34+); missing resources use fallback.
  onPrimaryContainer,

  /// Android `system_primary_fixed` resource family (API34+); missing resources use fallback.
  primaryFixed,

  /// Android `system_primary_fixed_dim` resource family (API34+); missing resources use fallback.
  primaryFixedDim,

  /// Android `system_on_primary_fixed` resource family (API34+); missing resources use fallback.
  onPrimaryFixed,

  /// Android `system_on_primary_fixed_variant` resource family (API34+); missing resources use fallback.
  onPrimaryFixedVariant,

  /// Android `system_primary_dim` resource family (API37.2+); missing resources use fallback.
  primaryDim,

  /// Android `system_secondary` resource family (API34+); missing resources use fallback.
  secondary,

  /// Android `system_on_secondary` resource family (API34+); missing resources use fallback.
  onSecondary,

  /// Android `system_secondary_container` resource family (API34+); missing resources use fallback.
  secondaryContainer,

  /// Android `system_on_secondary_container` resource family (API34+); missing resources use fallback.
  onSecondaryContainer,

  /// Android `system_secondary_fixed` resource family (API34+); missing resources use fallback.
  secondaryFixed,

  /// Android `system_secondary_fixed_dim` resource family (API34+); missing resources use fallback.
  secondaryFixedDim,

  /// Android `system_on_secondary_fixed` resource family (API34+); missing resources use fallback.
  onSecondaryFixed,

  /// Android `system_on_secondary_fixed_variant` resource family (API34+); missing resources use fallback.
  onSecondaryFixedVariant,

  /// Android `system_secondary_dim` resource family (API37.2+); missing resources use fallback.
  secondaryDim,

  /// Android `system_tertiary` resource family (API34+); missing resources use fallback.
  tertiary,

  /// Android `system_on_tertiary` resource family (API34+); missing resources use fallback.
  onTertiary,

  /// Android `system_tertiary_container` resource family (API34+); missing resources use fallback.
  tertiaryContainer,

  /// Android `system_on_tertiary_container` resource family (API34+); missing resources use fallback.
  onTertiaryContainer,

  /// Android `system_tertiary_fixed` resource family (API34+); missing resources use fallback.
  tertiaryFixed,

  /// Android `system_tertiary_fixed_dim` resource family (API34+); missing resources use fallback.
  tertiaryFixedDim,

  /// Android `system_on_tertiary_fixed` resource family (API34+); missing resources use fallback.
  onTertiaryFixed,

  /// Android `system_on_tertiary_fixed_variant` resource family (API34+); missing resources use fallback.
  onTertiaryFixedVariant,

  /// Android `system_tertiary_dim` resource family (API37.2+); missing resources use fallback.
  tertiaryDim,

  /// Android `system_error` resource family (API34+); missing resources use fallback.
  error,

  /// Android `system_on_error` resource family (API34+); missing resources use fallback.
  onError,

  /// Android `system_error_container` resource family (API34+); missing resources use fallback.
  errorContainer,

  /// Android `system_on_error_container` resource family (API34+); missing resources use fallback.
  onErrorContainer,

  /// Android `system_error_dim` resource family (API37.2+); missing resources use fallback.
  errorDim,

  /// Android `system_surface` resource family (API34+); missing resources use fallback.
  surface,

  /// Android `system_on_surface` resource family (API34+); missing resources use fallback.
  onSurface,

  /// Android `system_surface_variant` resource family (API34+); missing resources use fallback.
  surfaceVariant,

  /// Android `system_on_surface_variant` resource family (API34+); missing resources use fallback.
  onSurfaceVariant,

  /// Android `system_surface_dim` resource family (API34+); missing resources use fallback.
  surfaceDim,

  /// Android `system_surface_bright` resource family (API34+); missing resources use fallback.
  surfaceBright,

  /// Android `system_surface_container_lowest` resource family (API34+); missing resources use fallback.
  surfaceContainerLowest,

  /// Android `system_surface_container_low` resource family (API34+); missing resources use fallback.
  surfaceContainerLow,

  /// Android `system_surface_container` resource family (API34+); missing resources use fallback.
  surfaceContainer,

  /// Android `system_surface_container_high` resource family (API34+); missing resources use fallback.
  surfaceContainerHigh,

  /// Android `system_surface_container_highest` resource family (API34+); missing resources use fallback.
  surfaceContainerHighest,

  /// Android `system_surface_tint` resource family (API37+); missing resources use fallback.
  surfaceTint,

  /// Android `system_surface_disabled` resource family (API35+); missing resources use fallback.
  surfaceDisabled,

  /// Android `system_on_surface_disabled` resource family (API35+); missing resources use fallback.
  onSurfaceDisabled,

  /// Android `system_inverse_surface` resource family (API37+); missing resources use fallback.
  inverseSurface,

  /// Android `system_inverse_on_surface` resource family (API37+); missing resources use fallback.
  inverseOnSurface,

  /// Android `system_inverse_primary` resource family (API37+); missing resources use fallback.
  inversePrimary,

  /// Android `system_outline` resource family (API34+); missing resources use fallback.
  outline,

  /// Android `system_outline_variant` resource family (API34+); missing resources use fallback.
  outlineVariant,

  /// Android `system_outline_disabled` resource family (API35+); missing resources use fallback.
  outlineDisabled,

  /// Android `system_shadow` resource family (API37+); missing resources use fallback.
  shadow,

  /// Android `system_scrim` resource family (API37+); missing resources use fallback.
  scrim,

  /// Android `system_control_normal` resource family (API34+); missing resources use fallback.
  controlNormal,

  /// Android `system_control_activated` resource family (API34+); missing resources use fallback.
  controlActivated,

  /// Android `system_control_highlight` resource family (API34+); missing resources use fallback.
  controlHighlight,

  /// Android `system_palette_key_color_primary` resource family (API34+); missing resources use fallback.
  paletteKeyPrimary,

  /// Android `system_palette_key_color_secondary` resource family (API34+); missing resources use fallback.
  paletteKeySecondary,

  /// Android `system_palette_key_color_tertiary` resource family (API34+); missing resources use fallback.
  paletteKeyTertiary,

  /// Android `system_palette_key_color_neutral` resource family (API34+); missing resources use fallback.
  paletteKeyNeutral,

  /// Android `system_palette_key_color_neutral_variant` resource family (API34+); missing resources use fallback.
  paletteKeyNeutralVariant,

  /// Android `system_palette_key_color_error` resource family (API37.2+); missing resources use fallback.
  paletteKeyError,

  /// Android `system_background` resource family (API34+); missing resources use fallback.
  background,

  /// Android `system_on_background` resource family (API34+); missing resources use fallback.
  onBackground,
}

/// Android OS palette families, independent of the app Material theme.
enum AndroidSystemPalette {
  /// Native `system_accent1_*` palette, available from API31.
  accent1,

  /// Native `system_accent2_*` palette, available from API31.
  accent2,

  /// Native `system_accent3_*` palette, available from API31.
  accent3,

  /// Native `system_neutral1_*` palette, available from API31.
  neutral1,

  /// Native `system_neutral2_*` palette, available from API31.
  neutral2,

  /// Native `system_error_*` palette, available from API35.
  error,
}

/// Exact Android resource suffixes, from white (0) toward black (1000).
enum AndroidSystemShade {
  /// Exact native resource suffix `0`.
  shade0,

  /// Exact native resource suffix `10`.
  shade10,

  /// Exact native resource suffix `50`.
  shade50,

  /// Exact native resource suffix `100`.
  shade100,

  /// Exact native resource suffix `200`.
  shade200,

  /// Exact native resource suffix `300`.
  shade300,

  /// Exact native resource suffix `400`.
  shade400,

  /// Exact native resource suffix `500`.
  shade500,

  /// Exact native resource suffix `600`.
  shade600,

  /// Exact native resource suffix `700`.
  shade700,

  /// Exact native resource suffix `800`.
  shade800,

  /// Exact native resource suffix `900`.
  shade900,

  /// Exact native resource suffix `1000`.
  shade1000,
}

/// Native Android/Material theme color attributes, including local overlays.
enum AndroidThemeColor {
  /// Native theme `colorPrimary`; undefined attributes use fallback.
  primary,

  /// Native theme `colorOnPrimary`; undefined attributes use fallback.
  onPrimary,

  /// Native theme `colorPrimaryContainer`; undefined attributes use fallback.
  primaryContainer,

  /// Native theme `colorOnPrimaryContainer`; undefined attributes use fallback.
  onPrimaryContainer,

  /// Native theme `colorPrimaryFixed`; undefined attributes use fallback.
  primaryFixed,

  /// Native theme `colorPrimaryFixedDim`; undefined attributes use fallback.
  primaryFixedDim,

  /// Native theme `colorOnPrimaryFixed`; undefined attributes use fallback.
  onPrimaryFixed,

  /// Native theme `colorOnPrimaryFixedVariant`; undefined attributes use fallback.
  onPrimaryFixedVariant,

  /// Native theme `colorPrimaryInverse`; undefined attributes use fallback.
  primaryInverse,

  /// Native theme `colorPrimaryVariant`; undefined attributes use fallback.
  primaryVariant,

  /// Native theme `colorSecondary`; undefined attributes use fallback.
  secondary,

  /// Native theme `colorOnSecondary`; undefined attributes use fallback.
  onSecondary,

  /// Native theme `colorSecondaryContainer`; undefined attributes use fallback.
  secondaryContainer,

  /// Native theme `colorOnSecondaryContainer`; undefined attributes use fallback.
  onSecondaryContainer,

  /// Native theme `colorSecondaryFixed`; undefined attributes use fallback.
  secondaryFixed,

  /// Native theme `colorSecondaryFixedDim`; undefined attributes use fallback.
  secondaryFixedDim,

  /// Native theme `colorOnSecondaryFixed`; undefined attributes use fallback.
  onSecondaryFixed,

  /// Native theme `colorOnSecondaryFixedVariant`; undefined attributes use fallback.
  onSecondaryFixedVariant,

  /// Native theme `colorSecondaryVariant`; undefined attributes use fallback.
  secondaryVariant,

  /// Native theme `colorTertiary`; undefined attributes use fallback.
  tertiary,

  /// Native theme `colorOnTertiary`; undefined attributes use fallback.
  onTertiary,

  /// Native theme `colorTertiaryContainer`; undefined attributes use fallback.
  tertiaryContainer,

  /// Native theme `colorOnTertiaryContainer`; undefined attributes use fallback.
  onTertiaryContainer,

  /// Native theme `colorTertiaryFixed`; undefined attributes use fallback.
  tertiaryFixed,

  /// Native theme `colorTertiaryFixedDim`; undefined attributes use fallback.
  tertiaryFixedDim,

  /// Native theme `colorOnTertiaryFixed`; undefined attributes use fallback.
  onTertiaryFixed,

  /// Native theme `colorOnTertiaryFixedVariant`; undefined attributes use fallback.
  onTertiaryFixedVariant,

  /// Native theme `colorError`; undefined attributes use fallback.
  error,

  /// Native theme `colorOnError`; undefined attributes use fallback.
  onError,

  /// Native theme `colorErrorContainer`; undefined attributes use fallback.
  errorContainer,

  /// Native theme `colorOnErrorContainer`; undefined attributes use fallback.
  onErrorContainer,

  /// Native theme `android:colorBackground`; undefined attributes use fallback.
  background,

  /// Native theme `colorOnBackground`; undefined attributes use fallback.
  onBackground,

  /// Native theme `colorSurface`; undefined attributes use fallback.
  surface,

  /// Native theme `colorOnSurface`; undefined attributes use fallback.
  onSurface,

  /// Native theme `colorSurfaceVariant`; undefined attributes use fallback.
  surfaceVariant,

  /// Native theme `colorOnSurfaceVariant`; undefined attributes use fallback.
  onSurfaceVariant,

  /// Native theme `colorSurfaceInverse`; undefined attributes use fallback.
  surfaceInverse,

  /// Native theme `colorOnSurfaceInverse`; undefined attributes use fallback.
  onSurfaceInverse,

  /// Native theme `colorSurfaceBright`; undefined attributes use fallback.
  surfaceBright,

  /// Native theme `colorSurfaceDim`; undefined attributes use fallback.
  surfaceDim,

  /// Native theme `colorSurfaceContainerLowest`; undefined attributes use fallback.
  surfaceContainerLowest,

  /// Native theme `colorSurfaceContainerLow`; undefined attributes use fallback.
  surfaceContainerLow,

  /// Native theme `colorSurfaceContainer`; undefined attributes use fallback.
  surfaceContainer,

  /// Native theme `colorSurfaceContainerHigh`; undefined attributes use fallback.
  surfaceContainerHigh,

  /// Native theme `colorSurfaceContainerHighest`; undefined attributes use fallback.
  surfaceContainerHighest,

  /// Native theme `colorOutline`; undefined attributes use fallback.
  outline,

  /// Native theme `colorOutlineVariant`; undefined attributes use fallback.
  outlineVariant,

  /// Native theme `colorPrimarySurface`; undefined attributes use fallback.
  primarySurface,

  /// Native theme `colorOnPrimarySurface`; undefined attributes use fallback.
  onPrimarySurface,

  /// Native theme `colorContainer`; undefined attributes use fallback.
  container,

  /// Native theme `colorContainerChecked`; undefined attributes use fallback.
  containerChecked,

  /// Native theme `colorContainerUnchecked`; undefined attributes use fallback.
  containerUnchecked,

  /// Native theme `colorOnContainer`; undefined attributes use fallback.
  onContainer,

  /// Native theme `colorOnContainerChecked`; undefined attributes use fallback.
  onContainerChecked,

  /// Native theme `colorOnContainerUnchecked`; undefined attributes use fallback.
  onContainerUnchecked,

  /// Native theme `colorAccent`; undefined attributes use fallback.
  accent,

  /// Native theme `android:colorForeground`; undefined attributes use fallback.
  foreground,

  /// Native theme `android:colorForegroundInverse`; undefined attributes use fallback.
  foregroundInverse,

  /// Native theme `android:textColorPrimary`; undefined attributes use fallback.
  textPrimary,

  /// Native theme `android:textColorSecondary`; undefined attributes use fallback.
  textSecondary,

  /// Native theme `android:textColorTertiary`; undefined attributes use fallback.
  textTertiary,

  /// Native theme `android:textColorPrimaryInverse`; undefined attributes use fallback.
  textPrimaryInverse,

  /// Native theme `android:textColorSecondaryInverse`; undefined attributes use fallback.
  textSecondaryInverse,

  /// Native theme `android:textColorTertiaryInverse`; undefined attributes use fallback.
  textTertiaryInverse,

  /// Native theme `android:textColorHint`; undefined attributes use fallback.
  textHint,

  /// Native theme `android:textColorHintInverse`; undefined attributes use fallback.
  textHintInverse,

  /// Native theme `android:textColorLink`; undefined attributes use fallback.
  textLink,

  /// Native theme `android:textColorHighlight`; undefined attributes use fallback.
  textHighlight,

  /// Native theme `colorControlNormal`; undefined attributes use fallback.
  controlNormal,

  /// Native theme `colorControlActivated`; undefined attributes use fallback.
  controlActivated,

  /// Native theme `colorControlHighlight`; undefined attributes use fallback.
  controlHighlight,

  /// Native theme `colorButtonNormal`; undefined attributes use fallback.
  buttonNormal,

  /// Native theme `colorSwitchThumbNormal`; undefined attributes use fallback.
  switchThumbNormal,
}

// One private declaration variant extends the existing Color value. It stores
// only immutable intent, never a native context or a resolved current color.
final class _AndroidColor extends Color {
  const _AndroidColor.system(
    AndroidSystemColor color, {
    required this.fallback,
    AndroidColorAppearance appearance = AndroidColorAppearance.system,
  }) : kind = 6,
       name = color,
       variant = appearance,
       super(0);

  const _AndroidColor.palette(
    AndroidSystemPalette palette,
    AndroidSystemShade shade, {
    required this.fallback,
  }) : kind = 7,
       name = palette,
       variant = shade,
       super(0);

  const _AndroidColor.theme(AndroidThemeColor color, {required this.fallback})
    : kind = 8,
      name = color,
      variant = null,
      super(0);

  final int kind;
  final Enum name;
  final Enum? variant;
  final Color fallback;

  @override
  bool get _adaptive => true;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _AndroidColor &&
          kind == other.kind &&
          name == other.name &&
          variant == other.variant &&
          fallback == other.fallback;

  @override
  int get hashCode => Object.hash(kind, name, variant, fallback);

  @override
  String toString() =>
      'Color.android${switch (kind) {
        6 => 'System',
        7 => 'Palette',
        _ => 'Theme',
      }}'
      '($name${variant == null ? '' : ', $variant'}, fallback: $fallback)';
}

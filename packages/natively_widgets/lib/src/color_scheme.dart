// Copyright 2014 The Flutter Authors. All rights reserved.
// Adapted from Flutter 3.47.2, color_scheme.dart, revision d3b14c876900e553bc736ca19295fc09e3853e8e.
// Governed by the BSD license in ../assets/FLUTTER_LICENSE.
// Natively admits value/seed semantics only; native consumers are defined by ADR-0054.
// Public baseline names initialize private nullable storage for fallback getters.
// ignore_for_file: deprecated_member_use_from_same_package, prefer_initializing_formals

import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:natively_foundation/natively_foundation.dart';

/// Selects the pinned Material tonal palette generation strategy.
enum DynamicSchemeVariant {
  /// Low-chroma pastel generation; the default seed strategy.
  tonalSpot,

  /// Keeps generated palettes close to the seed's saturation and hue.
  fidelity,

  /// Generates grayscale roles.
  monochrome,

  /// Generates near-gray roles with a small amount of color.
  neutral,

  /// Uses a highly saturated primary palette.
  vibrant,

  /// Introduces primary-hue variation from the seed.
  expressive,

  /// Seed-oriented generation with an analogous tertiary palette.
  content,

  /// Playful hue variation whose palette omits the seed hue.
  rainbow,

  /// An alternative playful palette whose colors depart from the seed hue.
  fruitSalad,
}

/// Immutable semantic colors. Omitted optional roles use the baseline fallbacks.
///
/// Seed generation does not promise the seed itself as the primary color.
/// Native controls consume only their documented roles; explicit overrides can
/// change contrast relationships supplied by the generator.
class ColorScheme {
  /// Creates explicit semantic colors; required roles have no implicit defaults.
  /// Optional role getters document their fallbacks. Passing colors does not
  /// calculate contrast or promise that every native control consumes every role.
  const ColorScheme({
    required this.brightness,
    required this.primary,
    required this.onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? primaryFixed,
    Color? primaryFixedDim,
    Color? onPrimaryFixed,
    Color? onPrimaryFixedVariant,
    required this.secondary,
    required this.onSecondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? secondaryFixed,
    Color? secondaryFixedDim,
    Color? onSecondaryFixed,
    Color? onSecondaryFixedVariant,
    Color? tertiary,
    Color? onTertiary,
    Color? tertiaryContainer,
    Color? onTertiaryContainer,
    Color? tertiaryFixed,
    Color? tertiaryFixedDim,
    Color? onTertiaryFixed,
    Color? onTertiaryFixedVariant,
    required this.error,
    required this.onError,
    Color? errorContainer,
    Color? onErrorContainer,
    required this.surface,
    required this.onSurface,
    Color? surfaceDim,
    Color? surfaceBright,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? onSurfaceVariant,
    Color? outline,
    Color? outlineVariant,
    Color? shadow,
    Color? scrim,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? inversePrimary,
    Color? surfaceTint,
    @Deprecated(
      'Use surface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? background,
    @Deprecated(
      'Use onSurface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? onBackground,
    @Deprecated(
      'Use surfaceContainerHighest instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? surfaceVariant,
  }) : _primaryContainer = primaryContainer,
       _onPrimaryContainer = onPrimaryContainer,
       _primaryFixed = primaryFixed,
       _primaryFixedDim = primaryFixedDim,
       _onPrimaryFixed = onPrimaryFixed,
       _onPrimaryFixedVariant = onPrimaryFixedVariant,
       _secondaryContainer = secondaryContainer,
       _onSecondaryContainer = onSecondaryContainer,
       _secondaryFixed = secondaryFixed,
       _secondaryFixedDim = secondaryFixedDim,
       _onSecondaryFixed = onSecondaryFixed,
       _onSecondaryFixedVariant = onSecondaryFixedVariant,
       _tertiary = tertiary,
       _onTertiary = onTertiary,
       _tertiaryContainer = tertiaryContainer,
       _onTertiaryContainer = onTertiaryContainer,
       _tertiaryFixed = tertiaryFixed,
       _tertiaryFixedDim = tertiaryFixedDim,
       _onTertiaryFixed = onTertiaryFixed,
       _onTertiaryFixedVariant = onTertiaryFixedVariant,
       _errorContainer = errorContainer,
       _onErrorContainer = onErrorContainer,
       _surfaceDim = surfaceDim,
       _surfaceBright = surfaceBright,
       _surfaceContainerLowest = surfaceContainerLowest,
       _surfaceContainerLow = surfaceContainerLow,
       _surfaceContainer = surfaceContainer,
       _surfaceContainerHigh = surfaceContainerHigh,
       _surfaceContainerHighest = surfaceContainerHighest,
       _onSurfaceVariant = onSurfaceVariant,
       _outline = outline,
       _outlineVariant = outlineVariant,
       _shadow = shadow,
       _scrim = scrim,
       _inverseSurface = inverseSurface,
       _onInverseSurface = onInverseSurface,
       _inversePrimary = inversePrimary,
       _surfaceTint = surfaceTint,
       // DEPRECATED (newest deprecations at the bottom)
       _background = background,
       _onBackground = onBackground,
       _surfaceVariant = surfaceVariant;

  /// Generates roles from seedColor using the pinned Material palette algorithm.
  /// Defaults to light brightness, tonalSpot and contrastLevel 0. The seed need
  /// not equal the resulting primary. Non-null role overrides replace generated
  /// values and can change their contrast relationships. Native use remains
  /// limited to the documented per-control role mapping.
  factory ColorScheme.fromSeed({
    required Color seedColor,
    Brightness brightness = Brightness.light,
    DynamicSchemeVariant dynamicSchemeVariant = DynamicSchemeVariant.tonalSpot,
    double contrastLevel = 0.0,
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? primaryFixed,
    Color? primaryFixedDim,
    Color? onPrimaryFixed,
    Color? onPrimaryFixedVariant,
    Color? secondary,
    Color? onSecondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? secondaryFixed,
    Color? secondaryFixedDim,
    Color? onSecondaryFixed,
    Color? onSecondaryFixedVariant,
    Color? tertiary,
    Color? onTertiary,
    Color? tertiaryContainer,
    Color? onTertiaryContainer,
    Color? tertiaryFixed,
    Color? tertiaryFixedDim,
    Color? onTertiaryFixed,
    Color? onTertiaryFixedVariant,
    Color? error,
    Color? onError,
    Color? errorContainer,
    Color? onErrorContainer,
    Color? outline,
    Color? outlineVariant,
    Color? surface,
    Color? onSurface,
    Color? surfaceDim,
    Color? surfaceBright,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? onSurfaceVariant,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? inversePrimary,
    Color? shadow,
    Color? scrim,
    Color? surfaceTint,
    @Deprecated(
      'Use surface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? background,
    @Deprecated(
      'Use onSurface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? onBackground,
    @Deprecated(
      'Use surfaceContainerHighest instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? surfaceVariant,
  }) {
    final DynamicScheme scheme = _buildDynamicScheme(
      brightness,
      seedColor,
      dynamicSchemeVariant,
      contrastLevel,
    );

    return ColorScheme(
      primary: primary ?? Color(MaterialDynamicColors.primary.getArgb(scheme)),
      onPrimary:
          onPrimary ?? Color(MaterialDynamicColors.onPrimary.getArgb(scheme)),
      primaryContainer:
          primaryContainer ??
          Color(MaterialDynamicColors.primaryContainer.getArgb(scheme)),
      onPrimaryContainer:
          onPrimaryContainer ??
          Color(MaterialDynamicColors.onPrimaryContainer.getArgb(scheme)),
      primaryFixed:
          primaryFixed ??
          Color(MaterialDynamicColors.primaryFixed.getArgb(scheme)),
      primaryFixedDim:
          primaryFixedDim ??
          Color(MaterialDynamicColors.primaryFixedDim.getArgb(scheme)),
      onPrimaryFixed:
          onPrimaryFixed ??
          Color(MaterialDynamicColors.onPrimaryFixed.getArgb(scheme)),
      onPrimaryFixedVariant:
          onPrimaryFixedVariant ??
          Color(MaterialDynamicColors.onPrimaryFixedVariant.getArgb(scheme)),
      secondary:
          secondary ?? Color(MaterialDynamicColors.secondary.getArgb(scheme)),
      onSecondary:
          onSecondary ??
          Color(MaterialDynamicColors.onSecondary.getArgb(scheme)),
      secondaryContainer:
          secondaryContainer ??
          Color(MaterialDynamicColors.secondaryContainer.getArgb(scheme)),
      onSecondaryContainer:
          onSecondaryContainer ??
          Color(MaterialDynamicColors.onSecondaryContainer.getArgb(scheme)),
      secondaryFixed:
          secondaryFixed ??
          Color(MaterialDynamicColors.secondaryFixed.getArgb(scheme)),
      secondaryFixedDim:
          secondaryFixedDim ??
          Color(MaterialDynamicColors.secondaryFixedDim.getArgb(scheme)),
      onSecondaryFixed:
          onSecondaryFixed ??
          Color(MaterialDynamicColors.onSecondaryFixed.getArgb(scheme)),
      onSecondaryFixedVariant:
          onSecondaryFixedVariant ??
          Color(MaterialDynamicColors.onSecondaryFixedVariant.getArgb(scheme)),
      tertiary:
          tertiary ?? Color(MaterialDynamicColors.tertiary.getArgb(scheme)),
      onTertiary:
          onTertiary ?? Color(MaterialDynamicColors.onTertiary.getArgb(scheme)),
      tertiaryContainer:
          tertiaryContainer ??
          Color(MaterialDynamicColors.tertiaryContainer.getArgb(scheme)),
      onTertiaryContainer:
          onTertiaryContainer ??
          Color(MaterialDynamicColors.onTertiaryContainer.getArgb(scheme)),
      tertiaryFixed:
          tertiaryFixed ??
          Color(MaterialDynamicColors.tertiaryFixed.getArgb(scheme)),
      tertiaryFixedDim:
          tertiaryFixedDim ??
          Color(MaterialDynamicColors.tertiaryFixedDim.getArgb(scheme)),
      onTertiaryFixed:
          onTertiaryFixed ??
          Color(MaterialDynamicColors.onTertiaryFixed.getArgb(scheme)),
      onTertiaryFixedVariant:
          onTertiaryFixedVariant ??
          Color(MaterialDynamicColors.onTertiaryFixedVariant.getArgb(scheme)),
      error: error ?? Color(MaterialDynamicColors.error.getArgb(scheme)),
      onError: onError ?? Color(MaterialDynamicColors.onError.getArgb(scheme)),
      errorContainer:
          errorContainer ??
          Color(MaterialDynamicColors.errorContainer.getArgb(scheme)),
      onErrorContainer:
          onErrorContainer ??
          Color(MaterialDynamicColors.onErrorContainer.getArgb(scheme)),
      outline: outline ?? Color(MaterialDynamicColors.outline.getArgb(scheme)),
      outlineVariant:
          outlineVariant ??
          Color(MaterialDynamicColors.outlineVariant.getArgb(scheme)),
      surface: surface ?? Color(MaterialDynamicColors.surface.getArgb(scheme)),
      surfaceDim:
          surfaceDim ?? Color(MaterialDynamicColors.surfaceDim.getArgb(scheme)),
      surfaceBright:
          surfaceBright ??
          Color(MaterialDynamicColors.surfaceBright.getArgb(scheme)),
      surfaceContainerLowest:
          surfaceContainerLowest ??
          Color(MaterialDynamicColors.surfaceContainerLowest.getArgb(scheme)),
      surfaceContainerLow:
          surfaceContainerLow ??
          Color(MaterialDynamicColors.surfaceContainerLow.getArgb(scheme)),
      surfaceContainer:
          surfaceContainer ??
          Color(MaterialDynamicColors.surfaceContainer.getArgb(scheme)),
      surfaceContainerHigh:
          surfaceContainerHigh ??
          Color(MaterialDynamicColors.surfaceContainerHigh.getArgb(scheme)),
      surfaceContainerHighest:
          surfaceContainerHighest ??
          Color(MaterialDynamicColors.surfaceContainerHighest.getArgb(scheme)),
      onSurface:
          onSurface ?? Color(MaterialDynamicColors.onSurface.getArgb(scheme)),
      onSurfaceVariant:
          onSurfaceVariant ??
          Color(MaterialDynamicColors.onSurfaceVariant.getArgb(scheme)),
      inverseSurface:
          inverseSurface ??
          Color(MaterialDynamicColors.inverseSurface.getArgb(scheme)),
      onInverseSurface:
          onInverseSurface ??
          Color(MaterialDynamicColors.inverseOnSurface.getArgb(scheme)),
      inversePrimary:
          inversePrimary ??
          Color(MaterialDynamicColors.inversePrimary.getArgb(scheme)),
      shadow: shadow ?? Color(MaterialDynamicColors.shadow.getArgb(scheme)),
      scrim: scrim ?? Color(MaterialDynamicColors.scrim.getArgb(scheme)),
      surfaceTint:
          surfaceTint ?? Color(MaterialDynamicColors.primary.getArgb(scheme)),
      brightness: brightness,
      // DEPRECATED (newest deprecations at the bottom)
      background:
          background ?? Color(MaterialDynamicColors.background.getArgb(scheme)),
      onBackground:
          onBackground ??
          Color(MaterialDynamicColors.onBackground.getArgb(scheme)),
      surfaceVariant:
          surfaceVariant ??
          Color(MaterialDynamicColors.surfaceVariant.getArgb(scheme)),
    );
  }

  /// Palette brightness; match ThemeData.brightness when installing this scheme.
  final Brightness brightness;

  /// Main accent role for prominent components.
  final Color primary;

  /// Foreground intended for content on primary.
  final Color onPrimary;

  final Color? _primaryContainer;

  /// Less prominent primary-accent container. Omission falls back to primary.
  Color get primaryContainer => _primaryContainer ?? primary;

  final Color? _onPrimaryContainer;

  /// Foreground intended for primaryContainer. Omission falls back to onPrimary.
  Color get onPrimaryContainer => _onPrimaryContainer ?? onPrimary;

  final Color? _primaryFixed;

  /// Primary accent intended to stay fixed across brightness schemes. Omission falls back to primary.
  Color get primaryFixed => _primaryFixed ?? primary;

  final Color? _primaryFixedDim;

  /// Dimmer companion to primaryFixed. Omission falls back to primary.
  Color get primaryFixedDim => _primaryFixedDim ?? primary;

  final Color? _onPrimaryFixed;

  /// High-emphasis foreground on primaryFixed roles. Omission falls back to onPrimary.
  Color get onPrimaryFixed => _onPrimaryFixed ?? onPrimary;

  final Color? _onPrimaryFixedVariant;

  /// Lower-emphasis foreground on primaryFixed roles. Omission falls back to onPrimary.
  Color get onPrimaryFixedVariant => _onPrimaryFixedVariant ?? onPrimary;

  /// Supporting accent role.
  final Color secondary;

  /// Foreground intended for secondary.
  final Color onSecondary;

  final Color? _secondaryContainer;

  /// Supporting-accent container. Omission falls back to secondary.
  Color get secondaryContainer => _secondaryContainer ?? secondary;

  final Color? _onSecondaryContainer;

  /// Foreground intended for secondaryContainer. Omission falls back to onSecondary.
  Color get onSecondaryContainer => _onSecondaryContainer ?? onSecondary;

  final Color? _secondaryFixed;

  /// Supporting accent intended to stay fixed across brightness schemes. Omission falls back to secondary.
  Color get secondaryFixed => _secondaryFixed ?? secondary;

  final Color? _secondaryFixedDim;

  /// Dimmer companion to secondaryFixed. Omission falls back to secondary.
  Color get secondaryFixedDim => _secondaryFixedDim ?? secondary;

  final Color? _onSecondaryFixed;

  /// High-emphasis foreground on secondaryFixed roles. Omission falls back to onSecondary.
  Color get onSecondaryFixed => _onSecondaryFixed ?? onSecondary;

  final Color? _onSecondaryFixedVariant;

  /// Lower-emphasis foreground on secondaryFixed roles. Omission falls back to onSecondary.
  Color get onSecondaryFixedVariant => _onSecondaryFixedVariant ?? onSecondary;

  final Color? _tertiary;

  /// Contrasting accent for balancing primary and secondary. Omission falls back to secondary.
  Color get tertiary => _tertiary ?? secondary;

  final Color? _onTertiary;

  /// Foreground intended for tertiary. Omission falls back to onSecondary.
  Color get onTertiary => _onTertiary ?? onSecondary;

  final Color? _tertiaryContainer;

  /// Contrasting-accent container. Omission falls back to tertiary.
  Color get tertiaryContainer => _tertiaryContainer ?? tertiary;

  final Color? _onTertiaryContainer;

  /// Foreground intended for tertiaryContainer. Omission falls back to onTertiary.
  Color get onTertiaryContainer => _onTertiaryContainer ?? onTertiary;

  final Color? _tertiaryFixed;

  /// Contrasting accent intended to stay fixed across brightness schemes. Omission falls back to tertiary.
  Color get tertiaryFixed => _tertiaryFixed ?? tertiary;

  final Color? _tertiaryFixedDim;

  /// Dimmer companion to tertiaryFixed. Omission falls back to tertiary.
  Color get tertiaryFixedDim => _tertiaryFixedDim ?? tertiary;

  final Color? _onTertiaryFixed;

  /// High-emphasis foreground on tertiaryFixed roles. Omission falls back to onTertiary.
  Color get onTertiaryFixed => _onTertiaryFixed ?? onTertiary;

  final Color? _onTertiaryFixedVariant;

  /// Lower-emphasis foreground on tertiaryFixed roles. Omission falls back to onTertiary.
  Color get onTertiaryFixedVariant => _onTertiaryFixedVariant ?? onTertiary;

  /// Error indication color.
  final Color error;

  /// Foreground intended for error-colored content.
  final Color onError;

  final Color? _errorContainer;

  /// Container for error-related content. Omission falls back to error.
  Color get errorContainer => _errorContainer ?? error;

  final Color? _onErrorContainer;

  /// Foreground intended for errorContainer. Omission falls back to onError.
  Color get onErrorContainer => _onErrorContainer ?? onError;

  /// Base surface role.
  final Color surface;

  /// High-emphasis foreground intended for surface roles.
  final Color onSurface;

  final Color? _surfaceVariant;

  @Deprecated(
    'Use surfaceContainerHighest instead. '
    'This feature was deprecated after v3.18.0-0.1.pre.',
  )
  /// Legacy variant surface role; prefer surfaceContainerHighest. Omission falls back to surface.
  Color get surfaceVariant => _surfaceVariant ?? surface;

  final Color? _surfaceDim;

  /// Dim surface tonal role. Omission falls back to surface.
  Color get surfaceDim => _surfaceDim ?? surface;

  final Color? _surfaceBright;

  /// Bright surface tonal role. Omission falls back to surface.
  Color get surfaceBright => _surfaceBright ?? surface;

  final Color? _surfaceContainerLowest;

  /// Lowest-emphasis surface container tonal role. Omission falls back to surface.
  Color get surfaceContainerLowest => _surfaceContainerLowest ?? surface;

  final Color? _surfaceContainerLow;

  /// Low-emphasis surface container tonal role. Omission falls back to surface.
  Color get surfaceContainerLow => _surfaceContainerLow ?? surface;

  final Color? _surfaceContainer;

  /// Default surface container tonal role. Omission falls back to surface.
  Color get surfaceContainer => _surfaceContainer ?? surface;

  final Color? _surfaceContainerHigh;

  /// High-emphasis surface container tonal role. Omission falls back to surface.
  Color get surfaceContainerHigh => _surfaceContainerHigh ?? surface;

  final Color? _surfaceContainerHighest;

  /// Highest-emphasis surface container tonal role. Omission falls back to surface.
  Color get surfaceContainerHighest => _surfaceContainerHighest ?? surface;

  final Color? _onSurfaceVariant;

  /// Lower-emphasis foreground for surface content. Omission falls back to onSurface.
  Color get onSurfaceVariant => _onSurfaceVariant ?? onSurface;

  final Color? _outline;

  /// Visible component boundary role. Omission falls back to onBackground.
  Color get outline => _outline ?? onBackground;

  final Color? _outlineVariant;

  /// Subtle component boundary role. Omission falls back to onBackground.
  Color get outlineVariant => _outlineVariant ?? onBackground;

  final Color? _shadow;

  /// Shadow color value; does not itself enable native shadow rendering. Omission falls back to const Color(0xff000000).
  Color get shadow => _shadow ?? const Color(0xff000000);

  final Color? _scrim;

  /// Obscuring scrim color value; does not itself create an overlay. Omission falls back to const Color(0xff000000).
  Color get scrim => _scrim ?? const Color(0xff000000);

  final Color? _inverseSurface;

  /// Surface role for content contrasting with the surrounding scheme. Omission falls back to onSurface.
  Color get inverseSurface => _inverseSurface ?? onSurface;

  final Color? _onInverseSurface;

  /// Foreground intended for inverseSurface. Omission falls back to surface.
  Color get onInverseSurface => _onInverseSurface ?? surface;

  final Color? _inversePrimary;

  /// Accent intended for inverseSurface. Omission falls back to onPrimary.
  Color get inversePrimary => _inversePrimary ?? onPrimary;

  final Color? _surfaceTint;

  /// Surface tint value; does not imply Flutter elevation-overlay painting. Omission falls back to primary.
  Color get surfaceTint => _surfaceTint ?? primary;

  final Color? _background;

  @Deprecated(
    'Use surface instead. '
    'This feature was deprecated after v3.18.0-0.1.pre.',
  )
  /// Legacy background role; prefer surface. Omission falls back to surface.
  Color get background => _background ?? surface;

  final Color? _onBackground;

  @Deprecated(
    'Use onSurface instead. '
    'This feature was deprecated after v3.18.0-0.1.pre.',
  )
  /// Legacy background foreground role; prefer onSurface. Omission falls back to onSurface.
  Color get onBackground => _onBackground ?? onSurface;

  /// Replaces non-null supplied roles and retains other resolved values.
  /// Null cannot clear a role or restore its constructor fallback. This copies
  /// values; it does not regenerate a seeded palette or recalculate contrast.
  ColorScheme copyWith({
    Brightness? brightness,
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? primaryFixed,
    Color? primaryFixedDim,
    Color? onPrimaryFixed,
    Color? onPrimaryFixedVariant,
    Color? secondary,
    Color? onSecondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? secondaryFixed,
    Color? secondaryFixedDim,
    Color? onSecondaryFixed,
    Color? onSecondaryFixedVariant,
    Color? tertiary,
    Color? onTertiary,
    Color? tertiaryContainer,
    Color? onTertiaryContainer,
    Color? tertiaryFixed,
    Color? tertiaryFixedDim,
    Color? onTertiaryFixed,
    Color? onTertiaryFixedVariant,
    Color? error,
    Color? onError,
    Color? errorContainer,
    Color? onErrorContainer,
    Color? surface,
    Color? onSurface,
    Color? surfaceDim,
    Color? surfaceBright,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? onSurfaceVariant,
    Color? outline,
    Color? outlineVariant,
    Color? shadow,
    Color? scrim,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? inversePrimary,
    Color? surfaceTint,
    @Deprecated(
      'Use surface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? background,
    @Deprecated(
      'Use onSurface instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? onBackground,
    @Deprecated(
      'Use surfaceContainerHighest instead. '
      'This feature was deprecated after v3.18.0-0.1.pre.',
    )
    Color? surfaceVariant,
  }) {
    return ColorScheme(
      brightness: brightness ?? this.brightness,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      primaryFixed: primaryFixed ?? this.primaryFixed,
      primaryFixedDim: primaryFixedDim ?? this.primaryFixedDim,
      onPrimaryFixed: onPrimaryFixed ?? this.onPrimaryFixed,
      onPrimaryFixedVariant:
          onPrimaryFixedVariant ?? this.onPrimaryFixedVariant,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      onSecondaryContainer: onSecondaryContainer ?? this.onSecondaryContainer,
      secondaryFixed: secondaryFixed ?? this.secondaryFixed,
      secondaryFixedDim: secondaryFixedDim ?? this.secondaryFixedDim,
      onSecondaryFixed: onSecondaryFixed ?? this.onSecondaryFixed,
      onSecondaryFixedVariant:
          onSecondaryFixedVariant ?? this.onSecondaryFixedVariant,
      tertiary: tertiary ?? this.tertiary,
      onTertiary: onTertiary ?? this.onTertiary,
      tertiaryContainer: tertiaryContainer ?? this.tertiaryContainer,
      onTertiaryContainer: onTertiaryContainer ?? this.onTertiaryContainer,
      tertiaryFixed: tertiaryFixed ?? this.tertiaryFixed,
      tertiaryFixedDim: tertiaryFixedDim ?? this.tertiaryFixedDim,
      onTertiaryFixed: onTertiaryFixed ?? this.onTertiaryFixed,
      onTertiaryFixedVariant:
          onTertiaryFixedVariant ?? this.onTertiaryFixedVariant,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      errorContainer: errorContainer ?? this.errorContainer,
      onErrorContainer: onErrorContainer ?? this.onErrorContainer,
      surface: surface ?? this.surface,
      onSurface: onSurface ?? this.onSurface,
      surfaceDim: surfaceDim ?? this.surfaceDim,
      surfaceBright: surfaceBright ?? this.surfaceBright,
      surfaceContainerLowest:
          surfaceContainerLowest ?? this.surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      surfaceContainerHighest:
          surfaceContainerHighest ?? this.surfaceContainerHighest,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      outline: outline ?? this.outline,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      shadow: shadow ?? this.shadow,
      scrim: scrim ?? this.scrim,
      inverseSurface: inverseSurface ?? this.inverseSurface,
      onInverseSurface: onInverseSurface ?? this.onInverseSurface,
      inversePrimary: inversePrimary ?? this.inversePrimary,
      surfaceTint: surfaceTint ?? this.surfaceTint,
      // DEPRECATED (newest deprecations at the bottom)
      background: background ?? this.background,
      onBackground: onBackground ?? this.onBackground,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is ColorScheme &&
        other.brightness == brightness &&
        other.primary == primary &&
        other.onPrimary == onPrimary &&
        other.primaryContainer == primaryContainer &&
        other.onPrimaryContainer == onPrimaryContainer &&
        other.primaryFixed == primaryFixed &&
        other.primaryFixedDim == primaryFixedDim &&
        other.onPrimaryFixed == onPrimaryFixed &&
        other.onPrimaryFixedVariant == onPrimaryFixedVariant &&
        other.secondary == secondary &&
        other.onSecondary == onSecondary &&
        other.secondaryContainer == secondaryContainer &&
        other.onSecondaryContainer == onSecondaryContainer &&
        other.secondaryFixed == secondaryFixed &&
        other.secondaryFixedDim == secondaryFixedDim &&
        other.onSecondaryFixed == onSecondaryFixed &&
        other.onSecondaryFixedVariant == onSecondaryFixedVariant &&
        other.tertiary == tertiary &&
        other.onTertiary == onTertiary &&
        other.tertiaryContainer == tertiaryContainer &&
        other.onTertiaryContainer == onTertiaryContainer &&
        other.tertiaryFixed == tertiaryFixed &&
        other.tertiaryFixedDim == tertiaryFixedDim &&
        other.onTertiaryFixed == onTertiaryFixed &&
        other.onTertiaryFixedVariant == onTertiaryFixedVariant &&
        other.error == error &&
        other.onError == onError &&
        other.errorContainer == errorContainer &&
        other.onErrorContainer == onErrorContainer &&
        other.surface == surface &&
        other.onSurface == onSurface &&
        other.surfaceDim == surfaceDim &&
        other.surfaceBright == surfaceBright &&
        other.surfaceContainerLowest == surfaceContainerLowest &&
        other.surfaceContainerLow == surfaceContainerLow &&
        other.surfaceContainer == surfaceContainer &&
        other.surfaceContainerHigh == surfaceContainerHigh &&
        other.surfaceContainerHighest == surfaceContainerHighest &&
        other.onSurfaceVariant == onSurfaceVariant &&
        other.outline == outline &&
        other.outlineVariant == outlineVariant &&
        other.shadow == shadow &&
        other.scrim == scrim &&
        other.inverseSurface == inverseSurface &&
        other.onInverseSurface == onInverseSurface &&
        other.inversePrimary == inversePrimary &&
        other.surfaceTint == surfaceTint
        // DEPRECATED (newest deprecations at the bottom)
        &&
        other.background == background &&
        other.onBackground == onBackground &&
        other.surfaceVariant == surfaceVariant;
  }

  @override
  int get hashCode => Object.hash(
    brightness,
    primary,
    onPrimary,
    primaryContainer,
    onPrimaryContainer,
    secondary,
    onSecondary,
    secondaryContainer,
    onSecondaryContainer,
    tertiary,
    onTertiary,
    tertiaryContainer,
    onTertiaryContainer,
    error,
    onError,
    errorContainer,
    onErrorContainer,
    Object.hash(
      surface,
      onSurface,
      surfaceDim,
      surfaceBright,
      surfaceContainerLowest,
      surfaceContainerLow,
      surfaceContainer,
      surfaceContainerHigh,
      surfaceContainerHighest,
      onSurfaceVariant,
      outline,
      outlineVariant,
      shadow,
      scrim,
      inverseSurface,
      onInverseSurface,
      inversePrimary,
      surfaceTint,
      Object.hash(
        primaryFixed,
        primaryFixedDim,
        onPrimaryFixed,
        onPrimaryFixedVariant,
        secondaryFixed,
        secondaryFixedDim,
        onSecondaryFixed,
        onSecondaryFixedVariant,
        tertiaryFixed,
        tertiaryFixedDim,
        onTertiaryFixed,
        onTertiaryFixedVariant,
        // DEPRECATED (newest deprecations at the bottom)
        background,
        onBackground,
        surfaceVariant,
      ),
    ),
  );

  static DynamicScheme _buildDynamicScheme(
    Brightness brightness,
    Color seedColor,
    DynamicSchemeVariant schemeVariant,
    double contrastLevel,
  ) {
    assert(
      contrastLevel >= -1.0 && contrastLevel <= 1.0,
      'contrastLevel must be between -1.0 and 1.0 inclusive.',
    );
    final isDark = brightness == Brightness.dark;
    final Hct sourceColor = Hct.fromInt(
      seedColor.withValues(colorSpace: ColorSpace.sRGB).toARGB32(),
    );
    return switch (schemeVariant) {
      DynamicSchemeVariant.tonalSpot => SchemeTonalSpot(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.fidelity => SchemeFidelity(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.content => SchemeContent(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.monochrome => SchemeMonochrome(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.neutral => SchemeNeutral(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.vibrant => SchemeVibrant(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.expressive => SchemeExpressive(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.rainbow => SchemeRainbow(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
      DynamicSchemeVariant.fruitSalad => SchemeFruitSalad(
        sourceColorHct: sourceColor,
        isDark: isDark,
        contrastLevel: contrastLevel,
      ),
    };
  }
}

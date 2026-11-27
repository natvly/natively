// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
Map<String,int> colors(ColorScheme s) => {
    'primary': s.primary.toARGB32(),
    'onPrimary': s.onPrimary.toARGB32(),
    'primaryContainer': s.primaryContainer.toARGB32(),
    'onPrimaryContainer': s.onPrimaryContainer.toARGB32(),
    'primaryFixed': s.primaryFixed.toARGB32(),
    'primaryFixedDim': s.primaryFixedDim.toARGB32(),
    'onPrimaryFixed': s.onPrimaryFixed.toARGB32(),
    'onPrimaryFixedVariant': s.onPrimaryFixedVariant.toARGB32(),
    'secondary': s.secondary.toARGB32(),
    'onSecondary': s.onSecondary.toARGB32(),
    'secondaryContainer': s.secondaryContainer.toARGB32(),
    'onSecondaryContainer': s.onSecondaryContainer.toARGB32(),
    'secondaryFixed': s.secondaryFixed.toARGB32(),
    'secondaryFixedDim': s.secondaryFixedDim.toARGB32(),
    'onSecondaryFixed': s.onSecondaryFixed.toARGB32(),
    'onSecondaryFixedVariant': s.onSecondaryFixedVariant.toARGB32(),
    'tertiary': s.tertiary.toARGB32(),
    'onTertiary': s.onTertiary.toARGB32(),
    'tertiaryContainer': s.tertiaryContainer.toARGB32(),
    'onTertiaryContainer': s.onTertiaryContainer.toARGB32(),
    'tertiaryFixed': s.tertiaryFixed.toARGB32(),
    'tertiaryFixedDim': s.tertiaryFixedDim.toARGB32(),
    'onTertiaryFixed': s.onTertiaryFixed.toARGB32(),
    'onTertiaryFixedVariant': s.onTertiaryFixedVariant.toARGB32(),
    'error': s.error.toARGB32(),
    'onError': s.onError.toARGB32(),
    'errorContainer': s.errorContainer.toARGB32(),
    'onErrorContainer': s.onErrorContainer.toARGB32(),
    'surface': s.surface.toARGB32(),
    'onSurface': s.onSurface.toARGB32(),
    'surfaceVariant': s.surfaceVariant.toARGB32(),
    'surfaceDim': s.surfaceDim.toARGB32(),
    'surfaceBright': s.surfaceBright.toARGB32(),
    'surfaceContainerLowest': s.surfaceContainerLowest.toARGB32(),
    'surfaceContainerLow': s.surfaceContainerLow.toARGB32(),
    'surfaceContainer': s.surfaceContainer.toARGB32(),
    'surfaceContainerHigh': s.surfaceContainerHigh.toARGB32(),
    'surfaceContainerHighest': s.surfaceContainerHighest.toARGB32(),
    'onSurfaceVariant': s.onSurfaceVariant.toARGB32(),
    'outline': s.outline.toARGB32(),
    'outlineVariant': s.outlineVariant.toARGB32(),
    'shadow': s.shadow.toARGB32(),
    'scrim': s.scrim.toARGB32(),
    'inverseSurface': s.inverseSurface.toARGB32(),
    'onInverseSurface': s.onInverseSurface.toARGB32(),
    'inversePrimary': s.inversePrimary.toARGB32(),
    'surfaceTint': s.surfaceTint.toARGB32(),
    'background': s.background.toARGB32(),
    'onBackground': s.onBackground.toARGB32(),
};
void main() {
  test('record pinned source color roles', () {
    final rows = <Object>[];
    for (final seed in [0xff16834a, 0xff6750a4, 0xff000000, 0xffffffff]) {
      for (final variant in DynamicSchemeVariant.values) {
        for (final brightness in Brightness.values) {
          for (final contrast in [-1.0, 0.0, 0.5, 1.0]) {
            final scheme = ColorScheme.fromSeed(seedColor: Color(seed), brightness: brightness,
              dynamicSchemeVariant: variant, contrastLevel: contrast);
            rows.add({'seed':seed,'variant':variant.name,'brightness':brightness.name,
              'contrast':contrast,'colors':colors(scheme)});
          }
        }
      }
    }
    File('/tmp/natively-theme-probe/color_scheme_oracle.json').writeAsStringSync(jsonEncode({
      'frameworkRevision':'d3b14c876900e553bc736ca19295fc09e3853e8e',
      'frameworkSourceVersion':'3.47.2','materialColorUtilities':'0.13.0',
      'runtimeNote':'Pinned unmodified Flutter library sources executed using the installed Flutter tester runtime; value-only oracle, no UI conformance claim.',
      'cases':rows,
    }));
    expect(rows.length,288);
  });
}

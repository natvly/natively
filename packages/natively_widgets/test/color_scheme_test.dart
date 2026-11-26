// ignore_for_file: deprecated_member_use_from_same_package
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_widgets/src/color_scheme.dart';
import 'package:test/test.dart';

Map<String, int> _roles(ColorScheme s) => {
  'primary': s.primary.value,
  'onPrimary': s.onPrimary.value,
  'primaryContainer': s.primaryContainer.value,
  'onPrimaryContainer': s.onPrimaryContainer.value,
  'primaryFixed': s.primaryFixed.value,
  'primaryFixedDim': s.primaryFixedDim.value,
  'onPrimaryFixed': s.onPrimaryFixed.value,
  'onPrimaryFixedVariant': s.onPrimaryFixedVariant.value,
  'secondary': s.secondary.value,
  'onSecondary': s.onSecondary.value,
  'secondaryContainer': s.secondaryContainer.value,
  'onSecondaryContainer': s.onSecondaryContainer.value,
  'secondaryFixed': s.secondaryFixed.value,
  'secondaryFixedDim': s.secondaryFixedDim.value,
  'onSecondaryFixed': s.onSecondaryFixed.value,
  'onSecondaryFixedVariant': s.onSecondaryFixedVariant.value,
  'tertiary': s.tertiary.value,
  'onTertiary': s.onTertiary.value,
  'tertiaryContainer': s.tertiaryContainer.value,
  'onTertiaryContainer': s.onTertiaryContainer.value,
  'tertiaryFixed': s.tertiaryFixed.value,
  'tertiaryFixedDim': s.tertiaryFixedDim.value,
  'onTertiaryFixed': s.onTertiaryFixed.value,
  'onTertiaryFixedVariant': s.onTertiaryFixedVariant.value,
  'error': s.error.value,
  'onError': s.onError.value,
  'errorContainer': s.errorContainer.value,
  'onErrorContainer': s.onErrorContainer.value,
  'surface': s.surface.value,
  'onSurface': s.onSurface.value,
  'surfaceVariant': s.surfaceVariant.value,
  'surfaceDim': s.surfaceDim.value,
  'surfaceBright': s.surfaceBright.value,
  'surfaceContainerLowest': s.surfaceContainerLowest.value,
  'surfaceContainerLow': s.surfaceContainerLow.value,
  'surfaceContainer': s.surfaceContainer.value,
  'surfaceContainerHigh': s.surfaceContainerHigh.value,
  'surfaceContainerHighest': s.surfaceContainerHighest.value,
  'onSurfaceVariant': s.onSurfaceVariant.value,
  'outline': s.outline.value,
  'outlineVariant': s.outlineVariant.value,
  'shadow': s.shadow.value,
  'scrim': s.scrim.value,
  'inverseSurface': s.inverseSurface.value,
  'onInverseSurface': s.onInverseSurface.value,
  'inversePrimary': s.inversePrimary.value,
  'surfaceTint': s.surfaceTint.value,
  'background': s.background.value,
  'onBackground': s.onBackground.value,
};

void main() {
  test('all 49 roles match 288 pinned Flutter source oracle cases', () {
    final candidates = [
      'test/fixtures/color_scheme_flutter_3_47_2.json',
      'packages/natively_widgets/test/fixtures/color_scheme_flutter_3_47_2.json',
    ];
    final fixture =
        jsonDecode(
              File(
                candidates.firstWhere((p) => File(p).existsSync()),
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    expect(
      fixture['frameworkRevision'],
      'd3b14c876900e553bc736ca19295fc09e3853e8e',
    );
    for (final entry in fixture['cases'] as List<Object?>) {
      final row = entry as Map<String, Object?>;
      final actual = ColorScheme.fromSeed(
        seedColor: Color(row['seed'] as int),
        brightness: Brightness.values.byName(row['brightness'] as String),
        dynamicSchemeVariant: DynamicSchemeVariant.values.byName(
          row['variant'] as String,
        ),
        contrastLevel: (row['contrast'] as num).toDouble(),
      );
      expect(
        _roles(actual),
        row['colors'],
        reason:
            '${row['seed']} / ${row['variant']} / ${row['brightness']} / ${row['contrast']}',
      );
    }
  });

  const minimum = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xff112233),
    onPrimary: Color(0xffeeeeee),
    secondary: Color(0xff334455),
    onSecondary: Color(0xffdddddd),
    error: Color(0xff990000),
    onError: Color(0xffffffff),
    surface: Color(0xfffafafa),
    onSurface: Color(0xff101010),
  );

  test('all role overrides are retained by seed and copy constructors', () {
    final seeded = ColorScheme.fromSeed(
      seedColor: Colors.green,
      primary: const Color(4278190080),
      onPrimary: const Color(4278191080),
      primaryContainer: const Color(4278192080),
      onPrimaryContainer: const Color(4278193080),
      primaryFixed: const Color(4278194080),
      primaryFixedDim: const Color(4278195080),
      onPrimaryFixed: const Color(4278196080),
      onPrimaryFixedVariant: const Color(4278197080),
      secondary: const Color(4278198080),
      onSecondary: const Color(4278199080),
      secondaryContainer: const Color(4278200080),
      onSecondaryContainer: const Color(4278201080),
      secondaryFixed: const Color(4278202080),
      secondaryFixedDim: const Color(4278203080),
      onSecondaryFixed: const Color(4278204080),
      onSecondaryFixedVariant: const Color(4278205080),
      tertiary: const Color(4278206080),
      onTertiary: const Color(4278207080),
      tertiaryContainer: const Color(4278208080),
      onTertiaryContainer: const Color(4278209080),
      tertiaryFixed: const Color(4278210080),
      tertiaryFixedDim: const Color(4278211080),
      onTertiaryFixed: const Color(4278212080),
      onTertiaryFixedVariant: const Color(4278213080),
      error: const Color(4278214080),
      onError: const Color(4278215080),
      errorContainer: const Color(4278216080),
      onErrorContainer: const Color(4278217080),
      surface: const Color(4278218080),
      onSurface: const Color(4278219080),
      surfaceVariant: const Color(4278220080),
      surfaceDim: const Color(4278221080),
      surfaceBright: const Color(4278222080),
      surfaceContainerLowest: const Color(4278223080),
      surfaceContainerLow: const Color(4278224080),
      surfaceContainer: const Color(4278225080),
      surfaceContainerHigh: const Color(4278226080),
      surfaceContainerHighest: const Color(4278227080),
      onSurfaceVariant: const Color(4278228080),
      outline: const Color(4278229080),
      outlineVariant: const Color(4278230080),
      shadow: const Color(4278231080),
      scrim: const Color(4278232080),
      inverseSurface: const Color(4278233080),
      onInverseSurface: const Color(4278234080),
      inversePrimary: const Color(4278235080),
      surfaceTint: const Color(4278236080),
      background: const Color(4278237080),
      onBackground: const Color(4278238080),
    );
    final copied = minimum.copyWith(
      primary: const Color(4278190080),
      onPrimary: const Color(4278191080),
      primaryContainer: const Color(4278192080),
      onPrimaryContainer: const Color(4278193080),
      primaryFixed: const Color(4278194080),
      primaryFixedDim: const Color(4278195080),
      onPrimaryFixed: const Color(4278196080),
      onPrimaryFixedVariant: const Color(4278197080),
      secondary: const Color(4278198080),
      onSecondary: const Color(4278199080),
      secondaryContainer: const Color(4278200080),
      onSecondaryContainer: const Color(4278201080),
      secondaryFixed: const Color(4278202080),
      secondaryFixedDim: const Color(4278203080),
      onSecondaryFixed: const Color(4278204080),
      onSecondaryFixedVariant: const Color(4278205080),
      tertiary: const Color(4278206080),
      onTertiary: const Color(4278207080),
      tertiaryContainer: const Color(4278208080),
      onTertiaryContainer: const Color(4278209080),
      tertiaryFixed: const Color(4278210080),
      tertiaryFixedDim: const Color(4278211080),
      onTertiaryFixed: const Color(4278212080),
      onTertiaryFixedVariant: const Color(4278213080),
      error: const Color(4278214080),
      onError: const Color(4278215080),
      errorContainer: const Color(4278216080),
      onErrorContainer: const Color(4278217080),
      surface: const Color(4278218080),
      onSurface: const Color(4278219080),
      surfaceVariant: const Color(4278220080),
      surfaceDim: const Color(4278221080),
      surfaceBright: const Color(4278222080),
      surfaceContainerLowest: const Color(4278223080),
      surfaceContainerLow: const Color(4278224080),
      surfaceContainer: const Color(4278225080),
      surfaceContainerHigh: const Color(4278226080),
      surfaceContainerHighest: const Color(4278227080),
      onSurfaceVariant: const Color(4278228080),
      outline: const Color(4278229080),
      outlineVariant: const Color(4278230080),
      shadow: const Color(4278231080),
      scrim: const Color(4278232080),
      inverseSurface: const Color(4278233080),
      onInverseSurface: const Color(4278234080),
      inversePrimary: const Color(4278235080),
      surfaceTint: const Color(4278236080),
      background: const Color(4278237080),
      onBackground: const Color(4278238080),
    );
    final expected = <String, int>{
      'primary': 4278190080,
      'onPrimary': 4278191080,
      'primaryContainer': 4278192080,
      'onPrimaryContainer': 4278193080,
      'primaryFixed': 4278194080,
      'primaryFixedDim': 4278195080,
      'onPrimaryFixed': 4278196080,
      'onPrimaryFixedVariant': 4278197080,
      'secondary': 4278198080,
      'onSecondary': 4278199080,
      'secondaryContainer': 4278200080,
      'onSecondaryContainer': 4278201080,
      'secondaryFixed': 4278202080,
      'secondaryFixedDim': 4278203080,
      'onSecondaryFixed': 4278204080,
      'onSecondaryFixedVariant': 4278205080,
      'tertiary': 4278206080,
      'onTertiary': 4278207080,
      'tertiaryContainer': 4278208080,
      'onTertiaryContainer': 4278209080,
      'tertiaryFixed': 4278210080,
      'tertiaryFixedDim': 4278211080,
      'onTertiaryFixed': 4278212080,
      'onTertiaryFixedVariant': 4278213080,
      'error': 4278214080,
      'onError': 4278215080,
      'errorContainer': 4278216080,
      'onErrorContainer': 4278217080,
      'surface': 4278218080,
      'onSurface': 4278219080,
      'surfaceVariant': 4278220080,
      'surfaceDim': 4278221080,
      'surfaceBright': 4278222080,
      'surfaceContainerLowest': 4278223080,
      'surfaceContainerLow': 4278224080,
      'surfaceContainer': 4278225080,
      'surfaceContainerHigh': 4278226080,
      'surfaceContainerHighest': 4278227080,
      'onSurfaceVariant': 4278228080,
      'outline': 4278229080,
      'outlineVariant': 4278230080,
      'shadow': 4278231080,
      'scrim': 4278232080,
      'inverseSurface': 4278233080,
      'onInverseSurface': 4278234080,
      'inversePrimary': 4278235080,
      'surfaceTint': 4278236080,
      'background': 4278237080,
      'onBackground': 4278238080,
    };
    expect(_roles(seeded), expected);
    expect(_roles(copied), expected);
  });

  test('standard seed contrast preserves enabled semantic pairs', () {
    double luminance(Color color) {
      double linear(int channel) {
        final value = channel / 255;
        return value <= .04045
            ? value / 12.92
            : math.pow((value + .055) / 1.055, 2.4).toDouble();
      }

      return .2126 * linear(color.red) +
          .7152 * linear(color.green) +
          .0722 * linear(color.blue);
    }

    for (final variant in DynamicSchemeVariant.values) {
      for (final brightness in Brightness.values) {
        final value = ColorScheme.fromSeed(
          seedColor: const Color(0xff16834a),
          brightness: brightness,
          dynamicSchemeVariant: variant,
        );
        for (final pair in [
          (value.primary, value.onPrimary),
          (value.secondary, value.onSecondary),
          (value.tertiary, value.onTertiary),
          (value.error, value.onError),
          (value.surface, value.onSurface),
        ]) {
          final a = luminance(pair.$1), b = luminance(pair.$2);
          expect(
            (math.max(a, b) + .05) / (math.min(a, b) + .05),
            greaterThanOrEqualTo(4.5),
            reason: '$variant / $brightness / $pair',
          );
        }
      }
    }
  });

  test('omitted roles have baseline fallback relationships', () {
    expect(minimum.primaryContainer, const Color(0xff112233));
    expect(minimum.primaryFixedDim, const Color(0xff112233));
    expect(minimum.onPrimaryFixedVariant, const Color(0xffeeeeee));
    expect(minimum.tertiaryContainer, const Color(0xff334455));
    expect(minimum.onTertiaryContainer, const Color(0xffdddddd));
    expect(minimum.surfaceContainerHighest, const Color(0xfffafafa));
    expect(minimum.outline, const Color(0xff101010));
    expect(minimum.shadow, const Color(0xff000000));
    expect(minimum.inverseSurface, const Color(0xff101010));
    expect(minimum.onInverseSurface, const Color(0xfffafafa));
    expect(minimum.surfaceTint, const Color(0xff112233));
  });

  test('copyWith materializes fallback values before changing a base role', () {
    final changed = minimum.copyWith(primary: const Color(0xffabcdef));
    expect(changed.primary, const Color(0xffabcdef));
    expect(changed.primaryContainer, const Color(0xff112233));
    expect(changed.surfaceTint, const Color(0xff112233));
    expect(minimum.copyWith(), minimum);
    expect(minimum.copyWith().hashCode, minimum.hashCode);
  });

  test('deprecated background still participates in outline fallback', () {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Colors.blue,
      onPrimary: Colors.white,
      secondary: Colors.green,
      onSecondary: Colors.black,
      error: Colors.red,
      onError: Colors.white,
      surface: Colors.white,
      onSurface: Colors.black,
      onBackground: Color(0xff123456),
    );
    expect(scheme.outline, const Color(0xff123456));
    expect(scheme.outlineVariant, const Color(0xff123456));
  });

  test('explicit seed role overrides win without modifying other roles', () {
    final original = ColorScheme.fromSeed(seedColor: Colors.green);
    final overridden = ColorScheme.fromSeed(
      seedColor: Colors.green,
      primary: const Color(0xff123456),
      onPrimary: const Color(0xff654321),
    );
    expect(
      overridden,
      original.copyWith(
        primary: const Color(0xff123456),
        onPrimary: const Color(0xff654321),
      ),
    );
  });
}

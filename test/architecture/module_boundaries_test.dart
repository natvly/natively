import 'dart:io';

import 'package:test/test.dart';

import '../../tool/verify_architecture.dart';

void main() {
  group('Module Boundaries Verification', () {
    test('all packages adhere to docs/MODULE_BOUNDARIES.md', () {
      final result = Process.runSync(Platform.resolvedExecutable, [
        'run',
        'tool/verify_architecture.dart',
      ]);

      stdout.write(result.stdout);
      stderr.write(result.stderr);

      expect(
        result.exitCode,
        0,
        reason: 'Architecture boundary check failed. See output above.',
      );
    });

    test('natively_runtime dependency boundaries are strictly isolated', () {
      expect(
        allowedPackageDependencies['natively_runtime'],
        equals({'natively_foundation', 'natively_engine'}),
      );

      // Verify no pure framework, layout, or engine package depends on natively_runtime.
      const purePackages = [
        'natively_foundation',
        'natively_geometry',
        'natively_framework',
        'natively_layout',
        'natively_native_model',
        'natively_widgets',
        'natively_engine',
        'natively_ffi',
        'natively_plugins',
      ];

      for (final pkg in purePackages) {
        final deps = allowedPackageDependencies[pkg] ?? {};
        expect(
          deps.contains('natively_runtime'),
          isFalse,
          reason: '$pkg must not depend on natively_runtime',
        );
      }
    });

    test('only FFI transport packages may import dart:ffi', () {
      expect(packagesAllowedFfi, equals({'natively_ffi'}));
      expect(
        packagesAllowedFfi.contains('natively_runtime'),
        isFalse,
        reason:
            'natively_runtime must not directly import dart:ffi (coordinates via abstract boundaries)',
      );
    });

    group('Production package enumeration (Issue 3A)', () {
      test('rejects unknown rogue packages under packages/', () {
        final actual = [
          'natively_foundation',
          'common',
          'utils',
          'helpers',
          'experimental_runtime',
        ];
        final authoritative = allowedPackageDependencies.keys.toSet();

        final violations = validateProductionPackageNames(
          actual,
          authoritative,
        );

        expect(violations, hasLength(4));
        expect(
          violations.map((v) => v.package),
          containsAll(['common', 'utils', 'helpers', 'experimental_runtime']),
        );
        for (final v in violations) {
          expect(v.rule, contains('Unknown production package'));
          expect(v.rule, contains('No utility dumping ground'));
        }
      });

      test('accepts all authoritative production packages', () {
        final actual = allowedPackageDependencies.keys.toList();
        final authoritative = allowedPackageDependencies.keys.toSet();

        final violations = validateProductionPackageNames(
          actual,
          authoritative,
        );
        expect(violations, isEmpty);
      });
    });
  });
}

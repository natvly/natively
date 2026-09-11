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

    group('Pubspec dependency parser hardening', () {
      test('accepts allowed dependency with normal two-space indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
  natively_foundation:
''';
        final violations = validatePubspecDependencyContent(
          'natively_framework',
          pubspec,
          'pubspec.yaml',
        );
        expect(violations, isEmpty);
      });

      test('rejects forbidden dependency with four-space indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
    natively_layout:
''';
        final violations = validatePubspecDependencyContent(
          'natively_framework',
          pubspec,
          'pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.forbiddenTarget, 'natively_layout');
      });

      test('rejects forbidden dependency with six-space indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
      natively_native_model:
''';
        final violations = validatePubspecDependencyContent(
          'natively_framework',
          pubspec,
          'pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.forbiddenTarget, 'natively_native_model');
      });

      test(
        'does not mistake nested dependency configuration for a dependency',
        () {
          const pubspec = '''
name: natively_framework
dependencies:
    natively_foundation:
      path: ../natively_foundation
''';
          final violations = validatePubspecDependencyContent(
            'natively_framework',
            pubspec,
            'pubspec.yaml',
          );
          expect(violations, isEmpty);
        },
      );

      test('comments between dependency entries do not affect validation', () {
        const pubspec = '''
name: natively_framework
dependencies:
    natively_foundation:
    # forbidden edge follows
    natively_layout:
''';
        final violations = validatePubspecDependencyContent(
          'natively_framework',
          pubspec,
          'pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.forbiddenTarget, 'natively_layout');
      });
    });

    group('Dart directive parser hardening', () {
      test('rejects ordinary single-line forbidden import', () {
        const source = "import 'package:natively_layout/natively_layout.dart';";
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, hasLength(1));
      });

      test('rejects multiline forbidden import', () {
        const source = '''
import
    'package:natively_layout/natively_layout.dart';
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, hasLength(1));
      });

      test('rejects forbidden import with block comment before URI', () {
        const source = '''
import /* boundary bypass attempt */
    'package:natively_layout/natively_layout.dart';
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, hasLength(1));
      });

      test('rejects multiline forbidden export', () {
        const source = '''
export
    'package:natively_layout/natively_layout.dart';
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, hasLength(1));
      });

      test('rejects forbidden conditional import URI', () {
        const source = '''
import 'allowed.dart'
    if (dart.library.io) 'package:natively_layout/natively_layout.dart';
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, hasLength(1));
        expect(
          violations.single.forbiddenTarget,
          'package:natively_layout/natively_layout.dart',
        );
      });

      test('ignores fake import text inside comments', () {
        const source = '''
// import 'package:natively_layout/natively_layout.dart';
/* export 'package:natively_native_model/natively_native_model.dart'; */
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, isEmpty);
      });

      test('ignores fake import text inside ordinary strings', () {
        const source = '''
const text = "import 'package:natively_layout/natively_layout.dart';";
const other = "export 'package:natively_native_model/natively_native_model.dart';";
''';
        final violations = validateDartSourceContent(
          'natively_framework',
          source,
          'lib/test.dart',
        );
        expect(violations, isEmpty);
      });
    });
  });
}

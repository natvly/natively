import 'dart:io';

import 'package:test/test.dart';

import '../../tool/verify_hygiene.dart';

void main() {
  group('Repository Hygiene & Integrity Verification', () {
    test('integrity, metadata, gate, and phase boundary checks pass', () {
      final result = Process.runSync(Platform.resolvedExecutable, [
        'run',
        'tool/verify_hygiene.dart',
      ]);

      stdout.write(result.stdout);
      stderr.write(result.stderr);

      expect(
        result.exitCode,
        0,
        reason: 'Repository hygiene check failed. See output above.',
      );
    });

    group('Gate decision parser', () {
      test(
        'accepts valid GATE: PASSED WITH ACCEPTED LIMITATIONS in ## Decision',
        () {
          const content = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED WITH ACCEPTED LIMITATIONS

## Decision

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
```
''';
          final violations = validateGateDecisionContent(content, 'test.md');
          expect(violations, isEmpty);
        },
      );

      test('accepts valid GATE: PASSED in ## Decision', () {
        const content = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED

## Decision

```text
GATE: PASSED
```
''';
        final violations = validateGateDecisionContent(content, 'test.md');
        expect(violations, isEmpty);
      });

      test('accepts valid unfenced ## Decision', () {
        const content = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED

## Decision

GATE: PASSED
''';
        final violations = validateGateDecisionContent(content, 'test.md');
        expect(violations, isEmpty);
      });

      test('accepts valid ## Decision with CRLF line endings', () {
        const content =
            '# Flutter Zero Spike Results\r\n\r\n**Status:** COMPLETED\r\n**Gate:** PASSED\r\n\r\n## Decision\r\n\r\n```text\r\nGATE: PASSED\r\n```\r\n';
        final violations = validateGateDecisionContent(content, 'test.md');
        expect(violations, isEmpty);
      });

      test(
        'rejects template where GATE: PASSED appears in instructions but decision is PENDING',
        () {
          const templateContent = '''
# Flutter Zero Spike Results Template

Instructions: When the spike is done, set the gate to GATE: PASSED or GATE: PASSED WITH ACCEPTED LIMITATIONS.

**Status:** IN_PROGRESS
**Gate:** PENDING

## Decision

```text
GATE: PENDING
```
''';
          final violations = validateGateDecisionContent(
            templateContent,
            'template.md',
          );
          expect(violations, isNotEmpty);
          expect(
            violations.any(
              (v) =>
                  v.details.contains('GATE: PENDING') ||
                  v.details.contains('Pre-implementation gate requires'),
            ),
            isTrue,
          );
        },
      );

      test(
        'rejects original blank template failure pattern with BLOCKED UNTIL COMPLETED and GATE: NOT EVALUATED',
        () {
          const blankTemplate = '''
# Flutter Zero Spike Results

**Status:** NOT RUN

**Gate:** BLOCKED UNTIL COMPLETED

## Decision

```text
GATE: NOT EVALUATED
```

Valid final values:

```text
GATE: PASSED
GATE: PASSED WITH ACCEPTED LIMITATIONS
GATE: FAILED
```

If limitations affect architecture, reference an ADR.
''';
          final violations = validateGateDecisionContent(
            blankTemplate,
            'blank_template.md',
          );
          expect(violations, isNotEmpty);
          expect(
            violations.any(
              (v) =>
                  v.details.contains('GATE: NOT EVALUATED') ||
                  v.details.contains('BLOCKED UNTIL COMPLETED'),
            ),
            isTrue,
          );
        },
      );

      test('rejects higher-level heading ### Decision', () {
        const higherLevel = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED

### Decision

```text
GATE: PASSED
```
''';
        final violations = validateGateDecisionContent(
          higherLevel,
          'higher_level.md',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any((v) => v.details.contains('Missing or unparseable')),
          isTrue,
        );
      });

      test('rejects mid-line ## Decision', () {
        const midLine = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED

Some prefix text ## Decision

```text
GATE: PASSED
```
''';
        final violations = validateGateDecisionContent(midLine, 'mid_line.md');
        expect(violations, isNotEmpty);
        expect(
          violations.any((v) => v.details.contains('Missing or unparseable')),
          isTrue,
        );
      });

      test('rejects disagreement between **Gate:** header and ## Decision', () {
        const disagreement = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** PASSED

## Decision

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
```
''';
        final violations = validateGateDecisionContent(
          disagreement,
          'disagreement.md',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any(
            (v) =>
                v.check == 'Pre-implementation gate consistency' &&
                v.details.contains('**Gate:** PASSED') &&
                v.details.contains('GATE: PASSED WITH ACCEPTED LIMITATIONS'),
          ),
          isTrue,
        );
      });

      test('rejects **Gate:** header with redundant GATE: prefix', () {
        const withPrefix = '''
# Flutter Zero Spike Results

**Status:** COMPLETED
**Gate:** GATE: PASSED

## Decision

```text
GATE: PASSED
```
''';
        final violations = validateGateDecisionContent(
          withPrefix,
          'with_prefix.md',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any(
            (v) =>
                v.check == 'Pre-implementation gate consistency' &&
                v.details.contains('**Gate:** GATE: PASSED'),
          ),
          isTrue,
        );
      });

      test('accepts valid ## Decision when **Gate:** header is absent', () {
        const noHeader = '''
# Flutter Zero Spike Results

**Status:** COMPLETED

## Decision

```text
GATE: PASSED
```
''';
        final violations = validateGateDecisionContent(
          noHeader,
          'no_header.md',
        );
        expect(violations, isEmpty);
      });

      test('rejects document missing ## Decision section', () {
        const noDecisionContent = '''
# Flutter Zero Spike Results

Some text mentioning GATE: PASSED in passing.
''';
        final violations = validateGateDecisionContent(
          noDecisionContent,
          'no_decision.md',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any((v) => v.details.contains('Missing or unparseable')),
          isTrue,
        );
      });
    });

    group('Phase 0 boundary hardening (Issue 3B)', () {
      test('rejects unexpected dart files in natively_framework lib/', () {
        final files = ['lib/natively_framework.dart', 'lib/widget.dart'];
        final violations = validatePhase0LibFiles(
          'natively_framework',
          files,
          'packages/natively_framework',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Unexpected Dart file "lib/widget.dart" in natively_framework',
          ),
        );
      });

      test('rejects unexpected dart files in natively_framework lib/src/', () {
        final files = ['lib/natively_framework.dart', 'lib/src/element.dart'];
        final violations = validatePhase0LibFiles(
          'natively_framework',
          files,
          'packages/natively_framework',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Unexpected Dart file "lib/src/element.dart" in natively_framework',
          ),
        );
      });

      test('accepts canonical Phase 0 barrel for natively_framework', () {
        final files = ['lib/natively_framework.dart'];
        final violations = validatePhase0LibFiles(
          'natively_framework',
          files,
          'packages/natively_framework',
        );
        expect(violations, isEmpty);
      });

      test('rejects unexpected dart files in natively_layout lib/', () {
        final files = ['lib/natively_layout.dart', 'lib/box_constraints.dart'];
        final violations = validatePhase0LibFiles(
          'natively_layout',
          files,
          'packages/natively_layout',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Unexpected Dart file "lib/box_constraints.dart" in natively_layout',
          ),
        );
      });

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_framework',
        () {
          final files = [
            'lib/natively_framework.dart',
            'lib/src/element.dart',
            'lib/src/widget.dart',
            'lib/src/scheduler.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_framework',
            files,
            'packages/natively_framework',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_foundation',
        () {
          final files = [
            'lib/natively_foundation.dart',
            'lib/src/key.dart',
            'lib/src/errors.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_foundation',
            files,
            'packages/natively_foundation',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'Phase 4 permits only the scoped testing barrel and runtime activation',
        () {
          expect(
            validatePackageLibFiles('natively_widgets', [
              'lib/testing.dart',
            ], 'widgets'),
            isEmpty,
          );
          expect(
            validatePackageLibFiles('natively_framework', [
              'lib/testing.dart',
            ], 'framework'),
            hasLength(1),
          );
          expect(
            validatePackageLibFiles('natively_widgets', [
              'lib/fixture.dart',
            ], 'widgets'),
            hasLength(1),
          );
          expect(
            validatePackageLibFiles('natively_runtime', [
              'lib/src/runtime_adapter.dart',
            ], 'runtime'),
            isEmpty,
          );
          expect(
            validatePackageLibFiles('natively_plugins', [
              'lib/src/plugin.dart',
            ], 'plugins'),
            hasLength(1),
          );
        },
      );

      test(
        'validatePackageLibFiles rejects stray file directly under lib/ in activated packages',
        () {
          final files = ['lib/natively_framework.dart', 'lib/widget.dart'];
          final violations = validatePackageLibFiles(
            'natively_framework',
            files,
            'packages/natively_framework',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains(
              'Unexpected Dart file "lib/widget.dart" directly under lib/ in activated package natively_framework',
            ),
          );
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_layout',
        () {
          final files = [
            'lib/natively_layout.dart',
            'lib/src/layout_node.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_layout',
            files,
            'packages/natively_layout',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_geometry',
        () {
          final files = ['lib/natively_geometry.dart', 'lib/src/size.dart'];
          final violations = validatePackageLibFiles(
            'natively_geometry',
            files,
            'packages/natively_geometry',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_widgets',
        () {
          final files = ['lib/natively_widgets.dart', 'lib/src/sized_box.dart'];
          final violations = validatePackageLibFiles(
            'natively_widgets',
            files,
            'packages/natively_widgets',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_native_model',
        () {
          final files = [
            'lib/natively_native_model.dart',
            'lib/src/id.dart',
            'lib/src/node.dart',
            'lib/src/mutation.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_native_model',
            files,
            'packages/natively_native_model',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_engine',
        () {
          final files = [
            'lib/natively_engine.dart',
            'lib/src/diff.dart',
            'lib/src/dirty_queue.dart',
            'lib/src/engine.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_engine',
            files,
            'packages/natively_engine',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles accepts lib/src implementation files for natively_ffi',
        () {
          final files = [
            'lib/natively_ffi.dart',
            'lib/src/wire/protocol.dart',
            'lib/src/wire/encoder.dart',
            'lib/src/wire/decoder.dart',
          ];
          final violations = validatePackageLibFiles(
            'natively_ffi',
            files,
            'packages/natively_ffi',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'validatePackageLibFiles protects untouched future package natively_plugins against premature lib/src files',
        () {
          final files = ['lib/natively_plugins.dart', 'lib/src/plugin.dart'];
          final violations = validatePackageLibFiles(
            'natively_plugins',
            files,
            'packages/natively_plugins',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains(
              'Unexpected Dart file "lib/src/plugin.dart" in natively_plugins during Phase 0',
            ),
          );
        },
      );

      test(
        'rejects prohibited production class declarations inside Phase 0 barrel',
        () {
          const barrelWithWidget = '''
library;

abstract class Widget {
  const Widget();
}
''';
          final violations = validatePhase0BarrelContent(
            'natively_framework',
            barrelWithWidget,
            'packages/natively_framework/lib/natively_framework.dart',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains(
              'Found prohibited top-level declaration or statement in natively_framework barrel',
            ),
          );
          expect(violations.first.details, contains('Widget'));
        },
      );

      test(
        'rejects prohibited production layout declarations inside Phase 0 layout barrel',
        () {
          const barrelWithConstraints = '''
library;

class BoxConstraints {
  const BoxConstraints();
}
''';
          final violations = validatePhase0BarrelContent(
            'natively_layout',
            barrelWithConstraints,
            'packages/natively_layout/lib/natively_layout.dart',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains(
              'Found prohibited top-level declaration or statement in natively_layout barrel',
            ),
          );
          expect(violations.first.details, contains('BoxConstraints'));
        },
      );

      test(
        'rejects prohibited top-level function declaration in Phase 0 framework barrel',
        () {
          const barrelWithFunction = '''
library;

void reconcile() {
  // premature Phase 1 logic
}
''';
          final violations = validatePhase0BarrelContent(
            'natively_framework',
            barrelWithFunction,
            'packages/natively_framework/lib/natively_framework.dart',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains(
              'Found prohibited top-level declaration or statement in natively_framework barrel',
            ),
          );
          expect(violations.first.details, contains('void reconcile()'));
        },
      );

      test(
        'rejects prohibited top-level variable or constant in Phase 0 framework barrel',
        () {
          const barrelWithVar = '''
library;

final scheduler = Object();
const something = 42;
''';
          final violations = validatePhase0BarrelContent(
            'natively_framework',
            barrelWithVar,
            'packages/natively_framework/lib/natively_framework.dart',
          );
          expect(violations, hasLength(2));
          expect(
            violations.any(
              (v) => v.details.contains('final scheduler = Object();'),
            ),
            isTrue,
          );
          expect(
            violations.any((v) => v.details.contains('const something = 42;')),
            isTrue,
          );
        },
      );

      test('rejects artificial module class in Phase 0 barrel', () {
        const barrelWithModule = '''
library;

abstract final class NativelyFrameworkModule {
  static const String packageName = 'natively_framework';
}
''';
        final violations = validatePhase0BarrelContent(
          'natively_framework',
          barrelWithModule,
          'packages/natively_framework/lib/natively_framework.dart',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Found prohibited top-level declaration or statement'),
        );
        expect(violations.first.details, contains('NativelyFrameworkModule'));
      });

      test(
        'accepts canonical Phase 0 barrel content (documentation/directive-only)',
        () {
          const validBarrel = '''
/// Natively Framework library.
///
/// Owns Widget, Element, State, BuildContext, and framework lifecycle abstractions.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;
''';
          final violations = validatePhase0BarrelContent(
            'natively_framework',
            validBarrel,
            'packages/natively_framework/lib/natively_framework.dart',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'allows deprecation metadata on exports but rejects declarations',
        () {
          const metadata = "@Deprecated('Use Current.')\n";
          const target = 'packages/natively/lib/natively.dart';

          expect(
            validatePhase0BarrelContent(
              'natively',
              "${metadata}export 'src/current.dart' show Old;",
              target,
            ),
            isEmpty,
          );
          expect(
            validatePhase0BarrelContent(
              'natively',
              '${metadata}class Old {}',
              target,
            ),
            isNotEmpty,
          );
        },
      );

      test('accepts canonical Phase 0 layout barrel content with comments', () {
        const validBarrel = '''
/// Natively Layout library.
///
/// Owns BoxConstraints, layout tree nodes, and pure structural layout algorithms.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/LAYOUT.md`, and `ARCHITECTURE.md`.
library;

/* Multi-line comment explaining
   Phase 0 layout shell responsibilities.
   class BoxConstraints will come in Phase 2.
   void performLayout() will come in Phase 2.
*/
''';
        final violations = validatePhase0BarrelContent(
          'natively_layout',
          validBarrel,
          'packages/natively_layout/lib/natively_layout.dart',
        );
        expect(violations, isEmpty);
      });

      test('rejects statement packing after library directive', () {
        const barrel = '''
library; void reconcile() {}
''';
        final violations = validatePhase0BarrelContent(
          'natively_framework',
          barrel,
          'packages/natively_framework/lib/natively_framework.dart',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Prohibited content after directive semicolon'),
        );
        expect(violations.first.details, contains('void reconcile() {}'));
      });

      test('rejects statement packing after import directive', () {
        const barrel = '''
library;

import 'x.dart'; final scheduler = Object();
''';
        final violations = validatePhase0BarrelContent(
          'natively_framework',
          barrel,
          'packages/natively_framework/lib/natively_framework.dart',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Prohibited content after directive semicolon'),
        );
        expect(
          violations.first.details,
          contains('final scheduler = Object();'),
        );
      });
    });

    group('Approved dependency policy', () {
      test(
        'accepts internal package dependencies without external dependencies',
        () {
          const frameworkPubspec = '''
name: natively_framework
dependencies:
  natively_foundation:
dev_dependencies:
  test: ^1.32.0
''';
          final violations = validatePackageDependenciesContent(
            'natively_framework',
            frameworkPubspec,
            'packages/natively_framework/pubspec.yaml',
          );
          expect(violations, isEmpty);
        },
      );

      test(
        'rejects external production dependencies during Phase 0 (zero allowed)',
        () {
          const unapprovedPubspec = '''
name: natively_framework
dependencies:
  meta: ^1.19.0
  natively_foundation:
dev_dependencies:
  test: ^1.32.0
''';
          final violations = validatePackageDependenciesContent(
            'natively_framework',
            unapprovedPubspec,
            'packages/natively_framework/pubspec.yaml',
          );
          expect(violations, hasLength(1));
          expect(
            violations.first.details,
            contains('Unapproved external production dependency "meta"'),
          );
        },
      );

      test('rejects ffi external production dependency during Phase 0', () {
        const illegalFfiPubspec = '''
name: natively_ffi
dependencies:
  ffi: ^2.1.4
  natively_foundation:
  natively_native_model:
dev_dependencies:
  test: ^1.32.0
''';
        final violations = validatePackageDependenciesContent(
          'natively_ffi',
          illegalFfiPubspec,
          'packages/natively_ffi/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Unapproved external production dependency "ffi" in natively_ffi',
          ),
        );
      });

      test('allows test tooling in dev_dependencies', () {
        const devDepPubspec = '''
name: natively_layout
dependencies:
  natively_foundation:
dev_dependencies:
  test: ^1.32.0
  lints: ^5.1.1
''';
        final violations = validatePackageDependenciesContent(
          'natively_layout',
          devDepPubspec,
          'packages/natively_layout/pubspec.yaml',
        );
        expect(violations, isEmpty);
      });

      test('rejects flutter sdk package dependency when not approved', () {
        const flutterDepPubspec = '''
name: natively_framework
dependencies:
  flutter:
    sdk: flutter
dev_dependencies:
  test: ^1.32.0
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          flutterDepPubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Unapproved external production dependency "flutter" in natively_framework',
          ),
        );
      });
      test('rejects external dependency with four-space indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
    meta: ^1.19.0
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('meta'));
      });

      test('rejects external dependency with six-space indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
      meta: ^1.19.0
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('meta'));
      });

      test('ignores nested dependency configuration keys', () {
        const pubspec = '''
name: natively_framework
dependencies:
    natively_foundation:
      path: ../natively_foundation
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, isEmpty);
      });

      test('comments between dependencies do not affect policy checks', () {
        const pubspec = '''
name: natively_framework
dependencies:
    natively_foundation:
    # external dependency follows
    meta: ^1.19.0
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('meta'));
      });

      test('rejects Flutter SDK dependency with non-default indentation', () {
        const pubspec = '''
name: natively_framework
dependencies:
    flutter:
      sdk: flutter
''';
        final violations = validatePackageDependenciesContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('"flutter"'));
      });
    });

    group('Toolchain reproducibility (Issue 5)', () {
      test('accepts valid pinned canonical and minimum CI workflow', () {
        const validCi = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.13.2
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.12.0
''';
        final violations = validateCiSdkContent(
          validCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isEmpty);
      });

      test('accepts correct 3.12.0 min-sdk job in CI workflow', () {
        const validCi = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.13.2
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.12.0
''';
        final violations = validateCiSdkContent(
          validCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isEmpty);
      });

      test('rejects missing min-sdk job in CI workflow', () {
        const ciWithoutMinSdk = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.13.2
''';
        final violations = validateCiSdkContent(
          ciWithoutMinSdk,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('missing required "min-sdk" compatibility job'),
        );
        expect(
          violations.first.details,
          contains('Expected "min-sdk" job pinned to "sdk: 3.12.0"'),
        );
      });

      test('rejects wrong min-sdk version in CI workflow', () {
        const ciWithWrongMinSdk = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.13.2
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.11.0
''';
        final violations = validateCiSdkContent(
          ciWithWrongMinSdk,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('CI job "min-sdk" pins Dart SDK to "3.11.0"'),
        );
        expect(
          violations.first.details,
          contains('minimum supported SDK version is "3.12.0"'),
        );
      });

      test('rejects floating min-sdk version in CI workflow', () {
        const ciWithFloatingMinSdk = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.13.2
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: beta
''';
        final violations = validateCiSdkContent(
          ciWithFloatingMinSdk,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any(
            (v) => v.details.contains('unpinned floating channel "sdk: beta"'),
          ),
          isTrue,
        );
      });

      test('rejects floating sdk: stable in CI workflow', () {
        const unpinnedCi = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: stable
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.12.0
''';
        final violations = validateCiSdkContent(
          unpinnedCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any(
            (v) =>
                v.details.contains('unpinned floating channel "sdk: stable"'),
          ),
          isTrue,
        );
      });

      test('rejects floating sdk: latest in CI workflow', () {
        const unpinnedCi = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: latest
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.12.0
''';
        final violations = validateCiSdkContent(
          unpinnedCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isNotEmpty);
        expect(
          violations.any(
            (v) =>
                v.details.contains('unpinned floating channel "sdk: latest"'),
          ),
          isTrue,
        );
      });

      test('rejects mismatched SDK pin in canonical CI job', () {
        const mismatchedCi = '''
jobs:
  validate:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.14.0
  min-sdk:
    steps:
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: 3.12.0
''';
        final violations = validateCiSdkContent(
          mismatchedCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'pins Dart SDK to "3.14.0", but canonical repository version is "3.13.2"',
          ),
        );
      });

      test('accepts consistent package SDK constraint ^3.12.0', () {
        const pubspec = '''
name: natively_framework
environment:
  sdk: ^3.12.0
''';
        final violations = validatePackageSdkConstraintContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, isEmpty);
      });

      test('rejects inconsistent package SDK constraint', () {
        const pubspec = '''
name: natively_framework
environment:
  sdk: ^3.13.0
''';
        final violations = validatePackageSdkConstraintContent(
          'natively_framework',
          pubspec,
          'packages/natively_framework/pubspec.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'declares SDK constraint "^3.13.0", expected consistent minimum "^3.12.0"',
          ),
        );
      });

      test('accepts pinned Flutter compatibility baseline', () {
        const baseline = '''
Flutter: 3.47.2
Dart:    3.13.2
''';
        final violations = validateCompatibilityBaselineContent(
          baseline,
          'docs/COMPATIBILITY_BASELINE.md',
        );
        expect(violations, isEmpty);
      });

      test('rejects unpinned/altered Flutter compatibility baseline', () {
        const alteredBaseline = '''
Flutter: 3.48.0
Dart:    3.14.0
''';
        final violations = validateCompatibilityBaselineContent(
          alteredBaseline,
          'docs/COMPATIBILITY_BASELINE.md',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('must remain pinned to Flutter 3.47.2 and Dart 3.13.2'),
        );
      });

      test('accepts pinned Flutter Zero provenance', () {
        const provenance = '''
Flutter Zero remote: https://github.com/knopp/flutter_zero.git
Flutter Zero revision: 851a7be53b09c99a7ca52a5f32e5b627592ba1de
''';
        final violations = validateFlutterZeroProvenanceContent(
          provenance,
          'spikes/flutter_zero/RESULTS.md',
        );
        expect(violations, isEmpty);
      });

      test('rejects altered Flutter Zero revision', () {
        const alteredProvenance = '''
Flutter Zero remote: https://github.com/knopp/flutter_zero.git
Flutter Zero revision: 1234567890abcdef1234567890abcdef12345678
''';
        final violations = validateFlutterZeroProvenanceContent(
          alteredProvenance,
          'spikes/flutter_zero/RESULTS.md',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Flutter Zero provenance must remain remote'),
        );
      });

      test(
        'accepts analysis_options with spike app excluded under analyzer',
        () {
          const options = '''
include: package:lints/recommended.yaml

analyzer:
  # Exclude the Phase -1 Flutter Zero spike application.
  exclude:
    - spikes/flutter_zero/spike_app/**
  language:
    strict-casts: true
''';
          final violations = validateAnalysisOptionsExcludeContent(
            options,
            'analysis_options.yaml',
          );
          expect(violations, isEmpty);
        },
      );

      test('rejects analysis_options missing spike app exclusion', () {
        const options = '''
include: package:lints/recommended.yaml

analyzer:
  language:
    strict-casts: true
''';
        final violations = validateAnalysisOptionsExcludeContent(
          options,
          'analysis_options.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains(
            'Missing required exclusion "spikes/flutter_zero/spike_app/**"',
          ),
        );
      });

      test('rejects analysis_options missing analyzer section', () {
        const options = '''
include: package:lints/recommended.yaml

linter:
  rules:
    - avoid_dynamic_calls
''';
        final violations = validateAnalysisOptionsExcludeContent(
          options,
          'analysis_options.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Missing "analyzer:" section'),
        );
      });

      test('rejects analysis_options with duplicate analyzer sections', () {
        const options = '''
include: package:lints/recommended.yaml

analyzer:
  exclude:
    - spikes/flutter_zero/spike_app/**

analyzer:
  language:
    strict-casts: true
''';
        final violations = validateAnalysisOptionsExcludeContent(
          options,
          'analysis_options.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.first.details,
          contains('Duplicate or conflicting "analyzer:" sections found'),
        );
      });

      test('accepts CI validate job using canonical format helper', () {
        const validCi = '''
jobs:
  validate:
    steps:
      - run: dart run tool/format.dart --check
  min-sdk:
    steps:
      - run: dart analyze
''';
        final violations = validateCiFormatContent(
          validCi,
          '.github/workflows/ci.yaml',
        );
        expect(violations, isEmpty);
      });

      test('rejects missing formatter command in validate job', () {
        const ci = '''
jobs:
  validate:
    steps:
      - run: dart analyze
''';
        final violations = validateCiFormatContent(
          ci,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('must run'));
      });

      test('rejects formatter command that appears only in another job', () {
        const ci = '''
jobs:
  validate:
    steps:
      - run: dart analyze
  other:
    steps:
      - run: dart run tool/format.dart --check
''';
        final violations = validateCiFormatContent(
          ci,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('validate'));
      });

      test('rejects direct dart format invocation in validate job', () {
        const ci = '''
jobs:
  validate:
    steps:
      - run: dart run tool/format.dart --check
      - run: dart format --output=none --set-exit-if-changed .
''';
        final violations = validateCiFormatContent(
          ci,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(
          violations.single.details,
          contains('must not invoke "dart format" directly'),
        );
      });

      test('rejects canonical formatter command with extra spike argument', () {
        const ci = '''
jobs:
  validate:
    steps:
      - run: dart run tool/format.dart --check spikes/flutter_zero/spike_app
''';
        final violations = validateCiFormatContent(
          ci,
          '.github/workflows/ci.yaml',
        );
        expect(violations, hasLength(1));
        expect(violations.single.details, contains('must run exactly'));
      });

      test('accepts exact canonical formatter source roots', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'test',
          'tool',
        ], 'tool/format.dart');
        expect(violations, isEmpty);
      });

      test('rejects formatter scope that adds spikes', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'test',
          'tool',
          'spikes',
        ], 'tool/format.dart');
        expect(violations, hasLength(1));
      });

      test('rejects formatter scope that adds repository root', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'test',
          'tool',
          '.',
        ], 'tool/format.dart');
        expect(violations, hasLength(1));
      });

      test('rejects formatter scope that replaces a canonical root', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'lib',
          'tool',
        ], 'tool/format.dart');
        expect(violations, hasLength(1));
      });

      test('rejects formatter scope that removes a canonical root', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'tool',
        ], 'tool/format.dart');
        expect(violations, hasLength(1));
      });

      test('rejects formatter scope that directly adds spike app', () {
        final violations = validateCanonicalFormatPaths(const [
          'packages',
          'test',
          'tool',
          'spikes/flutter_zero/spike_app',
        ], 'tool/format.dart');
        expect(violations, hasLength(1));
      });
    });
  });
}

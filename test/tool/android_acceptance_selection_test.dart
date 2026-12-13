import 'dart:io';

import 'package:test/test.dart';

import '../../tool/src/android_acceptance_selection.dart';

void main() {
  final source = File(
    'test/fixtures/native_acceptance/'
    'CounterAcceptanceTest.kt',
  ).readAsStringSync();

  group('fixture selection', () {
    test('every selected entrypoint exists in the test harness', () {
      for (final group in selectAndroidGroups(source)) {
        final file = File(
          'test/fixtures/native_acceptance/dart/${group.entrypoint}',
        );
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    });

    test('AppBar methods select the demo and nothing else selects them', () {
      final groups = selectAndroidGroups(source);
      final demo = groups
          .where((group) => group.entrypoint == 'icon_button_app_bar_demo.dart')
          .toList();
      expect(demo.map((group) => group.methods.single), [
        'iconButtonAppBarPublicDemo',
        'iconButtonAppBarEnvironment',
      ]);
      expect(demo.map((group) => group.name).toSet(), hasLength(2));
      for (final group in demo) {
        expect(
          group.classArgument,
          '$androidAcceptanceClass#${group.methods.single}',
        );
      }
      final main = groups.singleWhere(
        (group) => group.entrypoint == 'main.dart',
      );
      for (final method in [
        for (final group in demo) ...group.methods,
        ...androidDeferred.keys,
      ]) {
        expect(main.methods, isNot(contains(method)), reason: method);
      }
    });

    test(
      'an unclassified method fails instead of running against main.dart',
      () {
        final fixtures = {
          ...androidFixtures,
          'main.dart': [...androidFixtures['main.dart']!]
            ..remove('testScrollingAcceptance'),
        };
        expect(
          () => selectAndroidGroups(source, fixtures: fixtures),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('would otherwise run against main.dart'),
                contains('testScrollingAcceptance'),
              ),
            ),
          ),
        );
        final withoutDemo = {...androidFixtures}
          ..remove('icon_button_app_bar_demo.dart');
        expect(
          () => selectAndroidGroups(source, fixtures: withoutDemo),
          throwsFormatException,
        );
      },
    );

    test('duplicate or missing methods fail', () {
      expect(
        () => selectAndroidGroups(
          source,
          fixtures: {
            ...androidFixtures,
            'scaffold_demo.dart': ['scaffoldBottomSpacingPublicDemo'],
          },
        ),
        throwsFormatException,
      );
      expect(
        () => selectAndroidGroups(
          source,
          deferred: {...androidDeferred, 'doesNotExist': 'main.dart'},
        ),
        throwsFormatException,
      );
    });

    test('selections and deferrals partition the whole inventory', () {
      final inventory = RegExp(
        r'@Test\s*\n\s*fun (\w+)\(',
      ).allMatches(source).map((match) => match.group(1)!).toList();
      final selected = [
        for (final group in selectAndroidGroups(source)) ...group.methods,
      ];
      expect({...selected, ...androidDeferred.keys}, inventory.toSet());
      expect(selected.length + androidDeferred.length, inventory.length);
    });
  });

  group('outcome classification', () {
    const selection = AndroidSelection('icon_button_app_bar_demo.dart', [
      'iconButtonAppBarPublicDemo',
      'iconButtonAppBarEnvironment',
    ]);
    AndroidCounts counts(int tests, {int failures = 0, int skipped = 0}) =>
        AndroidCounts(
          tests: tests,
          failures: failures,
          errors: 0,
          skipped: skipped,
        );
    final cases = <(String, AndroidSelection, int, AndroidCounts?, String)>[
      ('passed selection', selection, 0, counts(2), 'PASS'),
      ('all skipped', selection, 0, counts(2, skipped: 2), 'SKIP'),
      ('test failure', selection, 1, counts(2, failures: 1), 'FAIL'),
      ('Gradle failure with clean reports', selection, 1, counts(2), 'FAIL'),
      ('inventory mismatch', selection, 0, counts(1), 'FAIL'),
      (
        'zero selected',
        const AndroidSelection('main.dart', []),
        0,
        counts(0),
        'FAIL',
      ),
      ('no reports', selection, 1, null, 'BLOCKED'),
    ];
    for (final (name, group, exitCode, result, status) in cases) {
      test(name, () {
        final outcome = androidSelectionOutcome(
          selection: group,
          exitCode: exitCode,
          counts: result,
        );
        expect(outcome['status'], status, reason: '$outcome');
      });
    }

    test('JUnit report counts are summed across reports', () {
      final total = countAndroidReports([
        '<?xml version="1.0"?><testsuite name="a" tests="2" failures="1" '
            'errors="0" skipped="0"><testcase/></testsuite>',
        '<testsuite name="b" tests="3" failures="0" errors="1" skipped="1">',
      ]);
      expect(
        [
          total.tests,
          total.failures,
          total.errors,
          total.skipped,
          total.passed,
        ],
        [5, 1, 1, 1, 2],
      );
    });
  });
}

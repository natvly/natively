import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/src/ios_acceptance_selection.dart';

void main() {
  group('outcome classification', () {
    const passed = <String, Object?>{
      'result': 'Passed',
      'totalTestCount': 1,
      'passedTests': 1,
      'failedTests': 0,
      'skippedTests': 0,
    };
    const skipped = <String, Object?>{
      'result': 'Skipped',
      'totalTestCount': 1,
      'passedTests': 0,
      'failedTests': 0,
      'skippedTests': 1,
    };
    // Recorded shape of the failed GitHub native selection; counts matched.
    const failed = <String, Object?>{
      'result': 'Failed',
      'totalTestCount': 54,
      'passedTests': 47,
      'failedTests': 1,
      'skippedTests': 6,
      'testFailures': [
        {'failureText': 'XCTAssertGreaterThan: 0 > 0'},
      ],
    };
    const zero = <String, Object?>{
      'result': 'Passed',
      'totalTestCount': 0,
      'passedTests': 0,
      'failedTests': 0,
      'skippedTests': 0,
    };

    final cases = <(String, int, int, Map<String, Object?>, String?, String)>[
      ('passed selection', 1, 0, passed, null, 'PASS'),
      ('existing opt-in skip', 1, 0, skipped, null, 'SKIP'),
      ('GitHub native failure', 54, 65, failed, null, 'FAIL'),
      ('failure with zero subprocess exit', 54, 0, failed, null, 'FAIL'),
      ('inventory mismatch', 2, 0, passed, null, 'FAIL'),
      ('zero selected tests', 0, 0, zero, null, 'FAIL'),
      ('subprocess failure', 1, 65, passed, null, 'FAIL'),
      ('unavailable result parser', 1, 0, {}, 'xcresulttool failed', 'BLOCKED'),
    ];
    for (final (name, expected, exitCode, data, error, status) in cases) {
      test(name, () {
        final outcome = iosSelectionOutcome(
          name: name,
          entrypoint: 'main.dart',
          expected: expected,
          exitCode: exitCode,
          data: data,
          summaryError: error,
        );
        expect(outcome['status'], status, reason: '$outcome');
        expect(outcome['failures'], data['testFailures'] ?? const []);
      });
    }
  });

  group('fixture selection', () {
    final source = File(
      'test/fixtures/native_acceptance/RunnerTests.swift',
    ).readAsStringSync();

    test('hosted iOS jobs cover every active selection exactly once', () {
      final workflow =
          loadYaml(
                File('.github/workflows/platform-ci.yaml').readAsStringSync(),
              )
              as YamlMap;
      final jobs = workflow['jobs'] as YamlMap;
      final job = jobs["ios-fixtures"] as YamlMap;
      expect(job.containsKey('strategy'), isFalse);
      final shards = (job['steps'] as YamlList).cast<YamlMap>().where(
        (step) => step['run'] == 'dart run tool/test_generated_ios.dart',
      );
      expect(shards, hasLength(4));
      final groups = selectIosGroups(source);
      final selected = <String>[];
      for (final shard in shards) {
        final fixtures =
            ((shard['env'] as YamlMap)['NATIVELY_IOS_FIXTURES'] as String)
                .trim()
                .split(RegExp(r'\s+'));
        for (final fixture in fixtures) {
          final matching = groups.where((g) => g.entrypoint == fixture);
          expect(matching, isNotEmpty, reason: fixture);
          selected.addAll(matching.map((g) => g.name));
        }
      }
      expect(selected, unorderedEquals(groups.map((g) => g.name)));
      expect((jobs['ios'] as YamlMap)['needs'], 'ios-fixtures');
    });

    test('every selected entrypoint exists in the test harness', () {
      for (final group in selectIosGroups(source)) {
        final file = File(
          'test/fixtures/native_acceptance/dart/${group.entrypoint}',
        );
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    });

    test('AppBar acceptance tests launch the demo or their own fixtures', () {
      final groups = selectIosGroups(source);
      final native = groups.singleWhere((g) => g.name == nativeSelection);
      final selected = {
        for (final group in groups)
          if (group.name != nativeSelection) group.name: group,
      };
      const fixtures = {
        'testAppBarAvatarCompositionInspection': 'app_bar_avatar_main.dart',
        'testManagedAppBarPlainBodyInspection':
            'managed_app_bar_body_acceptance.dart',
        'testManagedAppBarLifecycleInspection':
            'managed_app_bar_lifecycle_acceptance.dart',
        'testManagedAppBarEnvironmentInspection':
            'icon_button_app_bar_demo.dart',
        'testManagedAppBarInitialFrame': 'icon_button_app_bar_demo.dart',
        'testManagedAppBarPublicInspection': 'icon_button_app_bar_demo.dart',
        'testIconButtonAppBarPublicInspection': 'icon_button_app_bar_demo.dart',
        'testIconButtonAppBarDirectionInspection':
            'icon_button_app_bar_demo.dart',
      };
      const drivers = {
        'testAppBarAvatarCompositionInspection':
            'testNativelyAppBarAvatarComposition',
        'testManagedAppBarPublicInspection':
            'testNativelyManagedAppBarPublicFlow',
        'testIconButtonAppBarPublicInspection':
            'testNativelyIconButtonAppBarPublicFlow',
        'testIconButtonAppBarDirectionInspection':
            'testNativelyIconButtonAppBarDirection',
      };
      for (final MapEntry(key: test, value: entry) in fixtures.entries) {
        expect(native.tests, isNot(contains(test)));
        expect(selected[test]?.entrypoint, entry, reason: test);
        expect(selected[test]?.driver, drivers[test], reason: test);
      }
    });

    test('relative correction tests use their self-contained native setup', () {
      const correctionTests = [
        'testCorrectScrollOffsetIsRelativeAndRejectsInvalidTargets',
        'testCorrectScrollOffsetLeavesStatusBarScrollToTopOffsetToUIKit',
      ];
      final groups = selectIosGroups(source);
      final native = groups.singleWhere(
        (group) => group.name == nativeSelection,
      );
      for (final method in correctionTests) {
        expect(native.tests, contains(method));
        expect(
          groups
              .where((group) => group.name != nativeSelection)
              .expand((group) => group.tests),
          isNot(contains(method)),
        );
        expect(iosDeferredTests, isNot(contains(method)));
      }
    });

    test('publication entry and exit tests use their isolated native host', () {
      const publicationTests = [
        'testPublicationDeclaredRetainedExitsRetireBeforeHandoff',
        'testPublicationNestedScrollEntriesPublishAtomically',
      ];
      final groups = selectIosGroups(source);
      final native = groups.singleWhere(
        (group) => group.name == nativeSelection,
      );

      for (final method in publicationTests) {
        expect(native.tests, contains(method));
        expect(
          groups
              .where((group) => group.name != nativeSelection)
              .expand((group) => group.tests),
          isNot(contains(method)),
        );
        expect(iosDeferredTests, isNot(contains(method)));
      }
    });

    test('search reversal uses the scene-backed native Runner harness', () {
      const method =
          'testSearchResultsInterruptedOpeningCompletesCleanupInScene';
      final groups = selectIosGroups(source);
      final native = groups.singleWhere(
        (group) => group.name == nativeSelection,
      );

      expect(native.tests, contains(method));
      expect(iosDeferredTests, isNot(contains(method)));
      expect(
        groups
            .where((group) => group.name != nativeSelection)
            .expand((group) => group.tests),
        isNot(contains(method)),
      );
    });

    test('paired drivers exist in ControlTests', () {
      final control = File(
        'tool/ios_navigation_control/ControlTests.swift',
      ).readAsStringSync();
      for (final driver in [
        ...iosPairedDrivers.values,
        ...iosDeferredTests.values.map((deferred) => deferred.driver).nonNulls,
      ]) {
        expect(control, contains('func $driver('), reason: driver);
      }
    });

    test(
      'progress visibility selects its fixture and lifecycle requires a driver',
      () {
        final groups = selectIosGroups(source);
        final visibility = groups.singleWhere(
          (group) => group.tests.contains(
            'testCircularProgressVisibilityAcrossNativePresentation',
          ),
        );
        expect(visibility.entrypoint, 'circular_progress_main.dart');
        expect(
          iosDeferredTests['testCircularProgressLifecycleInspection']
              ?.entrypoint,
          'circular_progress_main.dart',
        );
      },
    );

    test('an unclassified test fails instead of running against main.dart', () {
      final native = [...iosNativeTests]..remove('testScrollingAcceptance');
      expect(
        () => selectIosGroups(source, native: native),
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

      final fixtures = {...iosApplicationFixtures}
        ..remove('managed_app_bar_lifecycle_acceptance.dart');
      expect(
        () => selectIosGroups(source, fixtures: fixtures),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('testManagedAppBarLifecycleInspection'),
          ),
        ),
      );
    });

    test('a test classified twice or mapped to the wrong fixture fails', () {
      expect(
        () => selectIosGroups(
          source,
          native: [...iosNativeTests, 'testManagedAppBarInitialFrame'],
        ),
        throwsFormatException,
      );
      final fixtures = {...iosApplicationFixtures}
        ..remove('managed_app_bar_body_acceptance.dart')
        ..['main.dart'] = [
          ...iosApplicationFixtures['main.dart']!,
          'testManagedAppBarPlainBodyInspection',
        ];
      expect(
        () => selectIosGroups(source, fixtures: fixtures),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('documents lib/managed_app_bar_body_acceptance.dart'),
          ),
        ),
      );
      expect(
        () => selectIosGroups(
          source,
          native: [...iosNativeTests, 'testDoesNotExist'],
        ),
        throwsFormatException,
      );
    });

    test('a driver must belong to an application test', () {
      expect(
        () => selectIosGroups(
          source,
          drivers: {
            ...iosPairedDrivers,
            'testScrollingAcceptance': 'testNativelyNotesSwipe',
          },
        ),
        throwsFormatException,
      );
    });

    test('selections and deferrals partition the whole inventory', () {
      final inventory = RegExp(
        r'^\s*func (test\w+)\(',
        multiLine: true,
      ).allMatches(source).map((match) => match.group(1)!).toSet();
      final selected = [
        for (final group in selectIosGroups(source)) ...group.tests,
      ];
      expect(
        selected.toSet().intersection(iosDeferredTests.keys.toSet()),
        isEmpty,
      );
      expect({...selected, ...iosDeferredTests.keys}, inventory);
      expect(selected.length + iosDeferredTests.length, inventory.length);
    });
  });
}

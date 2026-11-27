// Fixture selection and result classification for generated Android acceptance.
//
// Every CounterAcceptanceTest method is classified explicitly. Each application
// flow runs in its own instrumentation process against its fixture APK, so it
// cannot inherit another flow's Dart state or run against canonical `main.dart`.
// Fixture-dependent methods not yet wired into CI are reported as deferred; an
// unclassified method fails selection.

/// The instrumentation class that owns every acceptance method.
const androidAcceptanceClass = 'com.natively.android.CounterAcceptanceTest';

/// Methods selected per fixture. `main.dart` is the generated app's canonical
/// counter entrypoint; its methods use the isolated native host or that
/// counter scene.
const androidFixtures = <String, List<String>>{
  'main.dart': [
    'activityRootCoversTheFullWindowEdgeToEdge',
    'boxDecorationAndTransformInstrumentationAcceptance',
    'boxDecorationShapePixelsAndIndependentChildLayout',
    'containerPaddingTextNativeFrameAcceptance',
    'genericNativeHierarchyRetainsEditorStateDuringSiblingChanges',
    'measurementMatchesTextViewWrapping',
    'nativeButtonUpdatesDartStateAndRetainsViews',
    'nativeTextFieldStylingRetainsRealEditText',
    'nativelyViewGroupDoesNotImplicitlyClipTransparentWrappers',
    'nextPreviousImeActionsTransferRealEditorFocusAndSelection',
    'testFlexNativeLayoutAcceptance',
    'testPhase10EnvironmentSnapshotAcceptance',
    'testScrollingAcceptance',
    'testStackNativeLayoutAcceptance',
    'themeFoundationMountedControlsAndSystemCallbacks',
  ],
  'app_bar_leading_acceptance.dart': ['appBarLeadingPublicFlow'],
  'icon_button_app_bar_demo.dart': [
    'iconButtonAppBarPublicDemo',
    'iconButtonAppBarEnvironment',
  ],
};

/// Fixture-dependent public demos outside the AppBar/IconButton surface. Each
/// fixture is inferred from the content the method waits for; none is run in
/// CI yet, and none runs against `main.dart`.
const androidDeferred = <String, String>{
  'nativeTitleIconPublicDemo': 'text_button_demo.dart',
  'textButtonCallbackUpdatesPublicDemo': 'text_button_demo.dart',
  'ordinaryTextScalePublicDemo': 'text_button_acceptance.dart',
  'textButtonPublicDemo': 'text_button_acceptance.dart',
  'styledTextButtonPublicDemo': 'text_button_acceptance.dart',
  'styledTextButtonAppearancePublicDemo': 'text_button_acceptance.dart',
  'buttonCompatibleUpdatesPublicDemo': 'button_demo.dart',
  'buttonLabelDisabledPublicDemo': 'button_demo.dart',
  'scaffoldBottomSpacingPublicDemo': 'scaffold_demo.dart',
  'scaffoldBodyExtensionPublicDemo': 'scaffold_demo.dart',
  'scaffoldFloatingActionPublicDemo': 'scaffold_demo.dart',
  'scaffoldPublicDemoMountedInspection': 'scaffold_demo.dart',
};

/// One Gradle instrumentation selection for a fixture entrypoint.
class AndroidSelection {
  const AndroidSelection(this.entrypoint, this.methods);

  final String entrypoint;
  final List<String> methods;

  String get name => entrypoint == 'main.dart' || methods.length != 1
      ? entrypoint.replaceAll('.dart', '')
      : methods.single;

  /// The AndroidJUnitRunner `class` argument selecting exactly these methods.
  String get classArgument =>
      methods.map((method) => '$androidAcceptanceClass#$method').join(',');
}

final _testMethod = RegExp(r'@Test\s*\n\s*fun (\w+)\(', multiLine: true);

/// Partitions the CounterAcceptanceTest inventory into fixture selections.
///
/// Throws [FormatException] unless every method is classified exactly once,
/// either in a fixture selection or as deferred.
List<AndroidSelection> selectAndroidGroups(
  String source, {
  Map<String, List<String>> fixtures = androidFixtures,
  Map<String, String> deferred = androidDeferred,
}) {
  final inventory = [
    for (final match in _testMethod.allMatches(source)) match.group(1)!,
  ];
  final classified = [
    for (final methods in fixtures.values) ...methods,
    ...deferred.keys,
  ];
  final duplicates = {
    for (final method in classified)
      if (classified.where((other) => other == method).length > 1) method,
  };
  final missing = classified.toSet().difference(inventory.toSet());
  final unclassified = inventory.toSet().difference(classified.toSet());
  if (duplicates.isNotEmpty || missing.isNotEmpty || unclassified.isNotEmpty) {
    throw FormatException(
      'CounterAcceptanceTest classification is incomplete. '
      'Unclassified (would otherwise run against main.dart): '
      '${unclassified.toList()..sort()}; '
      'classified more than once: ${duplicates.toList()..sort()}; '
      'missing from CounterAcceptanceTest: ${missing.toList()..sort()}',
    );
  }
  return [
    for (final entry in fixtures.entries)
      if (entry.value.isNotEmpty)
        if (entry.key == 'main.dart')
          AndroidSelection(entry.key, entry.value)
        else
          // Application flows mutate Dart state and may leave a singleTop
          // Activity alive. A separate instrumentation process owns each flow.
          for (final method in entry.value)
            AndroidSelection(entry.key, [method]),
  ];
}

/// Counts from one selection's JUnit XML reports.
class AndroidCounts {
  const AndroidCounts({
    required this.tests,
    required this.failures,
    required this.errors,
    required this.skipped,
  });

  final int tests;
  final int failures;
  final int errors;
  final int skipped;

  int get passed => tests - failures - errors - skipped;
}

/// Sums the `<testsuite>` counts of JUnit XML report contents.
AndroidCounts countAndroidReports(Iterable<String> reports) {
  var tests = 0, failures = 0, errors = 0, skipped = 0;
  int read(String suite, String name) =>
      int.parse(RegExp('$name="(\\d+)"').firstMatch(suite)?.group(1) ?? '0');
  for (final report in reports) {
    final suite = RegExp(r'<testsuite\b[^>]*>').firstMatch(report)?.group(0);
    if (suite == null) continue;
    tests += read(suite, 'tests');
    failures += read(suite, 'failures');
    errors += read(suite, 'errors');
    skipped += read(suite, 'skipped');
  }
  return AndroidCounts(
    tests: tests,
    failures: failures,
    errors: errors,
    skipped: skipped,
  );
}

/// Classifies one selection: Gradle and test failures, missing reports and
/// inventory mismatches stay distinct, and zero selected methods never pass.
Map<String, Object?> androidSelectionOutcome({
  required AndroidSelection selection,
  required int exitCode,
  required AndroidCounts? counts,
}) {
  final outcome = <String, Object?>{
    'selection': selection.name,
    'entrypoint': selection.entrypoint,
    'exit': exitCode,
    'expected': selection.methods.length,
    'actual': counts?.tests,
    'passed': counts?.passed,
    'failed': counts == null ? null : counts.failures + counts.errors,
    'skipped': counts?.skipped,
  };
  if (counts == null) {
    outcome
      ..['status'] = 'BLOCKED'
      ..['reason'] = 'No instrumentation reports';
  } else if (counts.failures + counts.errors > 0 || exitCode != 0) {
    outcome
      ..['status'] = 'FAIL'
      ..['reason'] = 'Instrumentation failed';
  } else if (selection.methods.isEmpty ||
      counts.tests != selection.methods.length) {
    outcome
      ..['status'] = 'FAIL'
      ..['reason'] = 'Selected test inventory does not match';
  } else {
    outcome['status'] = counts.skipped == counts.tests ? 'SKIP' : 'PASS';
  }
  return outcome;
}

// Fixture selection and result classification for generated iOS acceptance.
//
// Every RunnerTest is classified explicitly: native-only tests share one
// `main.dart` launch, application tests each get a fresh launch of their
// fixture (with a paired XCUITest driver where they need genuine input), and
// fixture-dependent tests not yet wired into CI are reported as deferred. An
// unclassified test fails selection, so none can silently run against
// `main.dart`.

/// Tests that run against the isolated native host or the canonical counter
/// scene, and so share one `main.dart` launch.
const iosNativeTests = <String>[
  'testBackgroundDecorationPaintsBelowNativeChildContent',
  'testClipNoneAllowsOverflowAndExplicitGeometryClipCanBeRemoved',
  'testContainerPaddingTextNativeFrameAcceptance',
  'testCorrectScrollOffsetIsRelativeAndRejectsInvalidTargets',
  'testCorrectScrollOffsetLeavesStatusBarScrollToTopOffsetToUIKit',
  'testCustomFamilyResolvesWeightAndStyleTogether',
  'testEnsureVisibleUsesRealUIKitOffsetAndTemporaryRange',
  'testExternalPublicationHandoffUsesTheRealSceneAndEventPath',
  'testFixedMaxLinesUsesUIKitViewportAndNativeScrolling',
  'testFlexNativeLayoutAcceptance',
  'testGenericUIKitHierarchyRetainsEditorDuringSiblingChanges',
  'testIosPrepublicationNativeSequenceCoherenceInExistingScene',
  'testKeyboardRangeRemainsReachableInsideFullyPreparedLazyContent',
  'testMeasurementMatchesUIKitWrapping',
  'testMissingDecorationAssetReportsActionableError',
  'testMissingDecorationFileReportsActionableError',
  'testMultilinePaddingBeforeScrollingAndPlaceholderIndependence',
  'testNativeTextFieldStylingRetainsRealUIKitEditor',
  'testNativeTextInputUsesRealUIKitAndBinaryEvents',
  'testNavigationSheetPreparationCapability',
  'testNavigationBarOptionsValidateAndClearPairedEnablement',
  'testSheetOwnsChromeDetentsAndReleasesAfterDismissal',
  'testSheetChromeProgrammaticDismissal',
  'testSheetChromeRestoredAfterPreparationRollback',
  'testNestedNavigatorUsesItsRouteAsUIKitContainmentParent',
  'testNextPreviousKeyboardActionsTransferRetainedUIKitFocus',
  'testOutlinedLabelPressUsesStockBorderedForegroundWithAppTint',
  'testOutlinedLabelRespectsExplicitAppearanceAndNativeStateColors',
  'testPhase10EnvironmentSnapshotAndLifecycleAcceptance',
  'testPublicationDeclaredRetainedExitsRetireBeforeHandoff',
  'testPublicationNestedScrollEntriesPublishAtomically',
  'testPublicationNoSlotNonScrollRemovalRejectsEntries',
  'testPublicationNoSlotScrollRemovalAdmitsTrailingLazyEntries',
  'testPublicationNoSlotScrollRemovalUsesRetainedContentOwnerInScene',
  'testPublicationNoSlotThenZeroOldInsertionPreservesSiblingInScene',
  'testPublicationOpenKeepsRealOldViewInertAndSiblingLiveInScene',
  'testPublicationOpenMatchesDartV5ExternalLiteral',
  'testPublicationOpenOverlapsInteractivePageBackCancellationInScene',
  'testPublicationOpenOverlapsInteractivePageBackCommitInScene',
  'testPublicationOpenPreservesAcceptedNativeScrollInScene',
  'testPublicationOpenPreservesAcceptedTouchAndBlocksNewNativeInputInScene',
  'testPublicationPublishMatchesDartV5ExternalLiteral',
  'testPublicationRecoveryActionsMatchDartV5ExternalLiterals',
  'testPublicationRecoveryStatusAbortReplayAndSuccessorInScene',
  'testPublicationStageKeepsRealCandidateUnpublishedThroughContentReady',
  'testPublicationStageMatchesDartV5ExternalLiteral',
  'testPublicationStagingCompartmentReceivesUIKitAppearanceAtRealBounds',
  'testRetainedLabelUsesNewStatePaletteOnNativeHighlight',
  'testDirectSearchReopeningLeavesRetainedResultsInsetAndOffsetToDartInScene',
  'testManagedResultsContentScrollMatchesUIKitDefaultInScene',
  'testManagedSearchReopeningKeepsRetainedResultsOffsetAndInsetInScene',
  'testSearchCloseReportsNativeQueryOutcomeInScene',
  'testSearchResultsInterruptedOpeningCompletesCleanupInScene',
  'testSceneColdActivitySelectsOnlyOneBrowsingDelivery',
  'testSceneRejectsUnorderedMultipleColdBrowsingActivities',
  'testScopedRetirementDismissesCommittedModalInScene',
  'testScopedRetirementDismissesCommittedSheetInScene',
  'testScopedRetirementWaitsForInteractivePageCancellationInScene',
  'testScopedRetirementWaitsForInteractivePageCommitInScene',
  'testScopedRetirementWaitsForModalDismissalInScene',
  'testScopedRetirementWaitsForProgrammaticPagePopInScene',
  'testScopedRetirementWaitsForProgrammaticPagePushInScene',
  'testScopedRetirementWaitsForSheetDismissalInScene',
  'testScrollingAcceptance',
  'testSelectableTextAndClipboardUseRealUIKit',
  'testSessionResetSupersedesActiveScopedPageTransitionInScene',
  'testSingleAndMultilineMinimumHeightPlacementEvidence',
  'testSingleLineEditorUsesNativeParagraphNormalization',
  'testStackNativeLayoutAcceptance',
  'testStandaloneBadgesKeepNativeItemAndSelection',
  'testSystemTextInteractionPreservesLogicalFocusAndNativeSelection',
  'testTextOnlyCorrectionRetainsObservedNativeRanges',
  'testUIKitAttributedAssignmentNormalizesParagraphBreaks',
  'testUIKitTextInputReplacementNormalizesParagraphBreaks',
  'testVisualBoxDecorationAndTransformAcceptance',
];

/// Tests that operate on the live Dart app rather than an isolated native host.
/// Each may change routes, dispatchers, editors or retirement state
/// irreversibly, so each gets its own launch.
const iosApplicationFixtures = <String, List<String>>{
  'circular_progress_main.dart': [
    'testCircularProgressVisibilityAcrossNativePresentation',
  ],
  'app_bar_composition_main.dart': ['testAppBarCompositionInspection'],
  'app_bar_avatar_main.dart': [
    'testAppBarAvatarCompositionInspection',
    'testAppBarAvatarLifecycleInspection',
  ],
  'main.dart': [
    'testSceneHasOneVisibleNativelyRootAndOneRuntimeOwner',
    'testCounterUIKitRoundTripRetainsObjects',
    'testNavigationSheetSynchronousDartPreparation',
    'testThemeFoundationMountedUIKit',
  ],
  'navigation_policy_main.dart': [
    'testPublicRouterPolicyApplicationRuntime',
    'testBrowsingActivityGuardedNestedSheetUsesNativePresenter',
    'testBrowsingActivityReplacesCommittedSheetWithPage',
    'testBrowsingActivityWaitsForActiveSheetDismissal',
  ],
  'navigation_router_main.dart': [
    'testPublicRouterPresentationApplicationRuntime',
    'testPublicRouterProductPopRetainsStoreActions',
    'testWarmBrowsingActivityRetainsPresenterThroughQueryAndNativeBack',
    'testWarmBrowsingActivityRetainsNativeEditorComposition',
  ],
  'navigation_retirement_main.dart': [
    'testMountedSiblingRetirementKeepsNativeEditorAndOwner',
    'testMountedFocusedRetiredEditorReleasesNativeOwnership',
    'testMountedRetirementInitialRouteAcceptsNativeHit',
    'testMountedRetiredEditorCanDeliverLateNativeInputAfterA2Mounts',
    'testMountedProgrammaticPageRetirementDisposesEachRouteOnce',
    'testMountedPublicationRecoversOneWithheldPublishedEvent',
    'testMountedRetirementRecreatesAWhileOldOwnerIsHeld',
  ],
  'navigation_nested_retirement_main.dart': [
    'testMountedNestedParentRetiresChildNativeOwnerFirst',
  ],
  'navigation_sheet_retirement_sibling_main.dart': [
    'testMountedRetiredSheetTerminalAfterA2Mounts',
  ],
  'navigation_modal_main.dart': ['testNativeOverlayApplicationRuntime'],
  'navigation_sheet_main.dart': [
    'testSheetContentTracksNativeDetentResize',
    'testSheetSequenceDetentThenOverlay',
    'testSheetSequenceOverlayThenDetent',
  ],
  'navigation_suffix_acceptance_main.dart': [
    'testSuffixRemovalApplicationRuntime',
  ],
  'navigation_public_main.dart': ['testPublicNavigationApplicationRuntime'],
  'navigation_interactive_acceptance_main.dart': [
    'testPublicNativeSwipeCommitAndCancellation',
  ],
  'icon_leaf_acceptance.dart': ['testStandaloneSymbolNaturalBounds'],
  'label_button_variants_main.dart': [
    'testLabelButtonVariantsMountedInspection',
  ],
  'managed_app_bar_body_acceptance.dart': [
    'testManagedAppBarPlainBodyInspection',
  ],
  'managed_app_bar_lifecycle_acceptance.dart': [
    'testManagedAppBarLifecycleInspection',
  ],
  'icon_button_app_bar_demo.dart': [
    'testManagedAppBarEnvironmentInspection',
    'testManagedAppBarInitialFrame',
    'testManagedAppBarPublicInspection',
    'testIconButtonAppBarPublicInspection',
    'testIconButtonAppBarDirectionInspection',
  ],
};

/// Observers that need genuine input from an XCUITest driver in
/// `tool/ios_navigation_control` (ControlTests), started once the observer runs.
const iosPairedDrivers = <String, String>{
  'testAppBarCompositionInspection': 'testNativelyAppBarComposition',
  'testAppBarAvatarCompositionInspection':
      'testNativelyAppBarAvatarComposition',
  'testManagedAppBarPublicInspection': 'testNativelyManagedAppBarPublicFlow',
  'testIconButtonAppBarPublicInspection':
      'testNativelyIconButtonAppBarPublicFlow',
  'testIconButtonAppBarDirectionInspection':
      'testNativelyIconButtonAppBarDirection',
};

/// A fixture-dependent test that CI does not run yet. It is never run against
/// `main.dart`; every run reports it as DEFERRED with this record.
class DeferredIosTest {
  const DeferredIosTest(this.entrypoint, this.driver);

  final String entrypoint;
  final String? driver;
}

/// Fixture-dependent observers outside the AppBar/IconButton surface. Fixture
/// and driver are inferred from content and names, not yet run as CI pairs.
const iosDeferredTests = <String, DeferredIosTest>{
  // The pager observer requires NATIVELY_PAGE_VIEW_ACCEPTANCE=1.
  'testPageViewUIKitAccessibilityActions': DeferredIosTest(
    'page_view_acceptance_main.dart',
    null,
  ),
  // These hosted tests live in their own XCTest classes with dedicated
  // fixture entrypoints. The RunnerTests selector does not launch them.
  'testRetainedViewsAndKeyboard': DeferredIosTest(
    'indexed_stack_acceptance.dart',
    null,
  ),
  'testRoutedAndImperativeDefaultsOptionsAndResults': DeferredIosTest(
    'native_sheet_options_main.dart',
    null,
  ),
  // This observer needs a source edit and actual VM-service reload/restart
  // within the observer's window, as described in maintained-hosted-tests.md.
  'testCircularProgressLifecycleInspection': DeferredIosTest(
    'circular_progress_main.dart',
    null,
  ),
  'testNativeTitleIconPublicInspection': DeferredIosTest(
    'text_button_demo.dart',
    'testNativelyNativeTitleIconPublicFlow',
  ),
  'testTextButtonCallbackUpdatesPublicInspection': DeferredIosTest(
    'text_button_demo.dart',
    'testNativelyTextButtonCallbackUpdates',
  ),
  'testTextButtonImplicitOverlayPublicInspection': DeferredIosTest(
    'text_button_demo.dart',
    'testNativelyTextButtonImplicitOverlayPublicFlow',
  ),
  'testOrdinaryTextScaleMountedInspection': DeferredIosTest(
    'text_button_acceptance.dart',
    'testNativelyOrdinaryTextScaleFlow',
  ),
  'testStyledTextButtonPublicMountedInspection': DeferredIosTest(
    'text_button_acceptance.dart',
    'testNativelyStyledTextButtonPublicFlow',
  ),
  'testStyledTextButtonAppearanceMountedInspection': DeferredIosTest(
    'text_button_acceptance.dart',
    'testNativelyStyledTextButtonAppearanceFlow',
  ),
  'testTextButtonPublicMountedInspection': DeferredIosTest(
    'text_button_acceptance.dart',
    'testNativelyTextButtonPublicFlow',
  ),
  'testButtonCompatibleUpdatesMountedInspection': DeferredIosTest(
    'button_demo.dart',
    'testNativelyButtonCompatibleUpdates',
  ),
  'testButtonLabelDisabledMountedInspection': DeferredIosTest(
    'button_demo.dart',
    'testNativelyButtonLabelDisabled',
  ),
  'testThemeDemoRotationGeometryAndIdentity': DeferredIosTest(
    'theme_demo.dart',
    'testNativelyThemeRotation',
  ),
  'testScaffoldBottomSpacingMountedInspection': DeferredIosTest(
    'scaffold_demo.dart',
    'testNativelyScaffoldBottomSpacing',
  ),
  'testScaffoldBodyExtensionMountedInspection': DeferredIosTest(
    'scaffold_demo.dart',
    'testNativelyScaffoldBodyExtension',
  ),
  'testScaffoldFloatingActionMountedInspection': DeferredIosTest(
    'scaffold_demo.dart',
    'testNativelyScaffoldFloatingAction',
  ),
  'testScaffoldManualInputMountedInspection': DeferredIosTest(
    'scaffold_demo.dart',
    'testNativelyScaffoldManualReturn',
  ),
  'testScaffoldDemoMountedKeyboardGeometryAndIdentity': DeferredIosTest(
    'scaffold_demo.dart',
    'testNativelyScaffoldDemo',
  ),
};

/// The name of the shared native-only selection.
const nativeSelection = 'native';

/// One xcodebuild selection: the fixture to build, the tests to run and, for
/// a paired observer, the ControlTests driver that supplies its input.
class IosSelection {
  const IosSelection(this.entrypoint, this.name, this.tests, {this.driver});

  final String entrypoint;
  final String name;
  final List<String> tests;
  final String? driver;
}

final _testFunction = RegExp(r'^\s*func (test\w+)\(', multiLine: true);

// A RunnerTest that documents its fixture with this comment must be mapped to
// it. Further doc-comment and attribute lines may follow before the function.
final _fixtureComment = RegExp(
  r'^\s*/// Runs with `lib/(\w+\.dart)`[^\n]*\n'
  r'(?:\s*///[^\n]*\n|\s*@\w+[^\n]*\n)*'
  r'\s*func (test\w+)\(',
  multiLine: true,
);

/// Partitions the RunnerTests inventory into the native group and one
/// selection per application test.
///
/// Throws [FormatException] unless every test is classified exactly once as
/// native, application or deferred, or when a documented application test
/// would select another fixture.
List<IosSelection> selectIosGroups(
  String source, {
  List<String> native = iosNativeTests,
  Map<String, List<String>> fixtures = iosApplicationFixtures,
  Map<String, String> drivers = iosPairedDrivers,
  Map<String, DeferredIosTest> deferred = iosDeferredTests,
}) {
  final inventory = [
    for (final match in _testFunction.allMatches(source)) match.group(1)!,
  ];
  final classified = [
    ...native,
    for (final tests in fixtures.values) ...tests,
    ...deferred.keys,
  ];
  final duplicates = {
    for (final test in classified)
      if (classified.where((other) => other == test).length > 1) test,
  };
  final missing = classified.toSet().difference(inventory.toSet());
  final unclassified = inventory.toSet().difference(classified.toSet());
  if (duplicates.isNotEmpty || missing.isNotEmpty || unclassified.isNotEmpty) {
    throw FormatException(
      'RunnerTests classification is incomplete. '
      'Unclassified (would otherwise run against main.dart): '
      '${unclassified.toList()..sort()}; '
      'classified more than once: ${duplicates.toList()..sort()}; '
      'missing from RunnerTests: ${missing.toList()..sort()}',
    );
  }
  final application = {for (final tests in fixtures.values) ...tests};
  final unpairedDrivers = drivers.keys.toSet().difference(application);
  if (unpairedDrivers.isNotEmpty) {
    throw FormatException(
      'Drivers for tests that are not application tests: '
      '${unpairedDrivers.toList()..sort()}',
    );
  }

  final entryOf = {
    for (final entry in fixtures.entries)
      for (final test in entry.value) test: entry.key,
    for (final entry in deferred.entries) entry.key: entry.value.entrypoint,
  };
  for (final documented in documentedIosFixtures(source).entries) {
    final selected = entryOf[documented.key];
    if (selected != documented.value) {
      throw FormatException(
        '${documented.key} documents lib/${documented.value} but selects '
        '${selected == null ? 'the native-only main.dart group' : 'lib/$selected'}',
      );
    }
  }

  return [
    IosSelection('main.dart', nativeSelection, [...native]..sort()),
    for (final entry in fixtures.entries)
      for (final test in entry.value)
        IosSelection(entry.key, test, [test], driver: drivers[test]),
  ];
}

/// Tests whose doc comment names the application fixture they need.
Map<String, String> documentedIosFixtures(String source) => {
  for (final match in _fixtureComment.allMatches(source))
    match.group(2)!: match.group(1)!,
};

/// Classifies one selection's XCTest result.
///
/// Keeps XCTest failures, inventory mismatches and unavailable results
/// distinct. A command that selected zero or the wrong number of tests is not
/// acceptance, and existing opt-in skips are never reported as passes.
Map<String, Object?> iosSelectionOutcome({
  required String name,
  required String entrypoint,
  required int expected,
  required int exitCode,
  required Map<String, Object?> data,
  String? summaryError,
}) {
  final outcome = <String, Object?>{
    'selection': name,
    'entrypoint': entrypoint,
    'exit': exitCode,
    'expected': expected,
    'actual': data['totalTestCount'],
    'passed': data['passedTests'],
    'failed': data['failedTests'],
    'skipped': data['skippedTests'],
    'failures': data['testFailures'] ?? const <Object?>[],
  };
  final failed = (data['failedTests'] as num?) ?? 0;
  if (summaryError != null) {
    outcome
      ..['status'] = 'BLOCKED'
      ..['reason'] = 'Cannot read XCTest results: $summaryError';
  } else if (exitCode != 0 ||
      failed != 0 ||
      !const {'Passed', 'Skipped'}.contains(data['result'])) {
    outcome
      ..['status'] = 'FAIL'
      ..['reason'] = 'XCTest execution failed';
  } else if (expected == 0 || data['totalTestCount'] != expected) {
    outcome
      ..['status'] = 'FAIL'
      ..['reason'] = 'Selected test inventory does not match';
  } else {
    outcome['status'] = data['skippedTests'] == expected ? 'SKIP' : 'PASS';
  }
  return outcome;
}

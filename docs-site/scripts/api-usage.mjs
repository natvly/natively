const groups = [
  ['App and state', 'Core framework; Runtime and tooling; Native navigation', [
    ['try', '/getting-started/#write-a-counter', 'runApp NativeApp Widget StatelessWidget StatefulWidget State BuildContext'],
    ['try', '/contracts/reconciliation/#keep-state-with-the-right-item', 'Key LocalKey ValueKey'],
    ['try', '/concepts/#share-a-setting-across-widgets', 'ChangeNotifier Listenable ValueNotifier ValueListenable InheritedWidget'],
    ['behavior', '/concepts/#share-a-setting-across-widgets', 'ListenableBuilder ValueListenableBuilder ValueWidgetBuilder TransitionBuilder'],
    ['try', '/concepts/#subscribe-to-one-inheritedmodel-aspect', 'InheritedModel'],
    ['try', '/contracts/runtime-lifecycle/#framework-error-reporting', 'FrameworkErrorDetails setFrameworkErrorObserver'],
    ['extension', '/contracts/reconciliation/#update-a-mounted-widget', 'Element InheritedElement InheritedModelElement'],
  ]],
  ['Geometry and layout', 'Geometry; Layout; Phase 8: Stack; Environment and display', [
    ['try', '/widgets/#lay-out-a-screen', 'Align Center Column Container Expanded Flexible Padding Row SizedBox EdgeInsets EdgeInsetsDirectional CrossAxisAlignment MainAxisAlignment MainAxisSize FlexFit'],
    ['try', '/contracts/layout/#fundamental-rule', 'BoxConstraints'],
    ['behavior', '/contracts/layout/#fundamental-rule', 'LayoutBuilder LayoutWidgetBuilder'],
    ['try', '/contracts/layout/#size-a-child-in-a-bounded-or-unbounded-parent', 'ConstrainedBox LimitedBox Flex Axis VerticalDirection'],
    ['try', '/widgets/#choose-a-layout', 'Stack Positioned'],
    ['try', '/adaptive-layout/#check-reading-direction-and-text-size', 'Alignment AlignmentDirectional Directionality PositionedDirectional TextDirection'],
    ['behavior', '/contracts/layout/#layout-values', 'AlignmentGeometry EdgeInsetsGeometry Offset Rect Size StackFit'],
    ['extension', '/test-your-app/#start-a-headless-bootstrap-fixture', 'CachedIntrinsicMeasurementService IntrinsicMeasurementService MeasurementCache MeasurementRequest MeasurementResult FfiMeasurementService'],
    ['extension', '/contracts/layout/#fundamental-rule', 'StackParentData'],
    ['try', '/adaptive-layout/#work-with-bars-and-the-keyboard', 'Scaffold SafeArea MediaQuery MediaQueryData Orientation'],
  ]],
  ['Lists and scrolling', 'Layout; Managed iOS primary scroll', [
    ['try', '/scrolling/#choose-a-scroll-view', 'BoxScrollView ScrollView ListView GridView SingleChildScrollView'],
    ['try', '/scrolling/#use-a-scroll-controller-to-return-to-top', 'Scrollbar ScrollController ScrollPosition Curve Curves'],
    ['try', '/scrolling/#choose-keyboard-and-safe-area-behavior', 'ScrollViewKeyboardDismissBehavior'],
    ['behavior', '/scrolling/#choose-keyboard-and-safe-area-behavior', 'IOSContentInsetAdjustmentBehavior'],
    ['try', '/scrolling/#anchor-a-message-thread-and-reorder-variable-height-rows', 'SliverChildBuilderDelegate SliverChildDelegate'],
    ['behavior', '/scrolling/#choose-a-grid-or-child-delegate', 'SliverChildListDelegate SliverGridDelegate SliverGridDelegateWithFixedCrossAxisCount SliverGridDelegateWithMaxCrossAxisExtent'],
    ['behavior', '/scrolling/#choose-a-grid-or-child-delegate', 'Cubic'],
  ]],
  ['Decoration and transforms', 'Decoration and painting; Phase 9: Box Decoration and Container Composition', [
    ['try', '/theming/#decorate-and-transform-a-card', 'BoxDecoration DecoratedBox Border BorderRadius BorderSide Radius BoxShape BoxShadow Clip ClipRect ClipRRect ClipOval LinearGradient Transform'],
    ['try', '/theming/#add-native-liquid-glass', 'GlassContainer GlassGroup GlassShape GlassStyle'],
    ['try', '/theming/#stretch-an-asset-and-paint-file-or-memory-images', 'DecorationImage FileImage MemoryImage'],
    ['behavior', '/theming/#choose-a-decoration-option', 'BorderStyle Decoration DecorationPosition Gradient GradientRotation GradientTransform RadialGradient SweepGradient TileMode BlendMode BlurStyle ImageRepeat Matrix4'],
  ]],
  ['Text and images', 'Native controls; Phase 12; Reusable static Image composition', [
    ['try', '/text-and-images/#choose-display-text-or-selectable-text', 'Text SelectableText TextSpan InlineSpan TextStyle FontWeight'],
    ['try', '/text-and-images/#copy-a-value-with-clipboard', 'Clipboard ClipboardData'],
    ['extension', '/test-your-app/#replace-a-service-in-a-headless-test', 'ClipboardPlatformService'],
    ['try', '/text-and-images/#load-a-bundled-image', 'Image AssetImage ImageFrameBuilder ImageErrorWidgetBuilder BoxFit'],
    ['try', '/text-and-images/#keep-the-layout-steady-during-loading', 'NetworkImage ImageProvider'],
    ['behavior', '/text-and-images/#choose-type-and-overflow', 'FontStyle TextAlign TextOverflow DefaultTextStyle TextScaler'],
  ]],
  ['Native text entry', 'Native controls; Phase 13: Native text input', [
    ['try', '/forms/#validate-a-profile-form', 'TextField TextEditingController FocusNode TextInputAction TextInputType InputDecoration'],
    ['behavior', '/forms/#keep-fields-reachable', 'Form FormState FormField FormFieldState TextFormField AutovalidateMode AutofillGroup AutofillGroupState AutofillContextAction AutofillHints TextInputFormatter FilteringTextInputFormatter LengthLimitingTextInputFormatter MaxLengthEnforcement'],
    ['try', '/forms/#edit-secrets-and-notes', 'InputBorder OutlineInputBorder UnderlineInputBorder TextCapitalization'],
    ['try', '/forms/#restore-a-draft-and-select-part-of-it', 'TextEditingValue TextRange TextSelection'],
    ['behavior', '/contracts/text-input/#change-selection-and-editing-values', 'TextPosition'],
  ]],
  ['Buttons and icons', 'First configured TextButton; Independent public button widgets; Adaptive icons', [
    ['try', '/actions/#choose-a-labeled-or-icon-action', 'TextButton IconButton Icon IconData'],
    ['try', '/actions/#choose-a-native-button-variant', 'FilledButton OutlinedButton ElevatedButton'],
    ['try', '/theming/#apply-a-widgetstateproperty-to-a-button', 'FilledButtonTheme FilledButtonThemeData OutlinedButtonTheme OutlinedButtonThemeData ElevatedButtonTheme ElevatedButtonThemeData'],
    ['try', '/actions/#pair-platform-icons-and-provide-a-fallback', 'Icons SFSymbol SFSymbols'],
    ['try', '/theming/#apply-a-widgetstateproperty-to-a-button', 'ButtonStyle TextButtonTheme TextButtonThemeData IconButtonTheme IconButtonThemeData WidgetState WidgetStateProperty WidgetStatePropertyAll'],
    ['try', '/actions/#group-toolbar-actions-and-style-standalone-buttons', 'IOSButtonStyle IOSButtonAppearance'],
    ['behavior', '/actions/#configure-button-size-and-appearance', 'IconAlignment MaterialTapTargetSize VisualDensity IOSButtonConfiguration IOSButtonCornerStyle IOSButtonStateColors IOSControlSize OutlinedBorder RoundedRectangleBorder StadiumBorder'],
    ['behavior', '/theming/#apply-a-widgetstateproperty-to-a-button', 'WidgetStatesConstraint WidgetStateMap WidgetPropertyResolver WidgetStateMapper WidgetStatesController'],
    ['legacy', '/actions/#choose-a-labeled-or-icon-action', 'IOSIconButtonAppearance IOSIconButtonConfiguration IOSIconButtonStyle'],
  ]],
  ['Menus and progress', 'Experimental native MenuAnchor; Experimental circular progress and passive AppBar status', [
    ['try', '/actions/#show-progress-and-group-related-commands', 'MenuAnchor MenuAnchorChildBuilder MenuController MenuItemButton CircularProgressIndicator'],
    ['try', '/contracts/native-menus/#add-checked-actions-and-submenus', 'CheckboxMenuButton SubmenuButton'],
    ['behavior', '/contracts/circular-progress/#show-a-known-amount', 'AndroidCircularProgressVariant IOSActivityIndicatorStyle'],
  ]],
  ['AppBar and Search', 'Phase 15B–E; Experimental AppBar title sizes, action grouping, and search', [
    ['try', '/navigation/#choose-appbar-title-and-actions', 'AppBar AppBarTitleSize'],
    ['try', '/actions/#group-toolbar-actions-and-style-standalone-buttons', 'IOSAppBarStyle IOSBarActionGroup IOSBarItemStyle'],
    ['behavior', '/navigation/#choose-appbar-title-and-actions', 'AndroidAppBarStyle AndroidAppBarTitleAlignment AndroidCollapsingSize IOSLargeTitleDisplayMode'],
    ['try', '/search/#search-titles-and-select-a-result', 'AppBarSearch AppBarSearchController'],
    ['behavior', '/search/#choose-how-search-opens', 'AppBarSearchEntry AppBarSearchPlacement'],
  ]],
  ['Navigation bars and tabs', 'Paired Scaffold navigation shell; Standalone NavigationBar; NavigationBar options', [
    ['try', '/tabs/#keep-two-sections-mounted', 'NavigationBar IndexedStack'],
    ['try', '/tabs/#add-history-per-tab', 'NavigationShell NavigationBranch'],
    ['try', '/contracts/navigation-bar/#configure-navigationdestination', 'NavigationDestination'],
    ['try', '/contracts/navigation-bar/#use-iosnavigationbaroptions', 'IOSNavigationBarOptions IOSTabPresentation IOSTabBarMinimizeBehavior'],
    ['try', '/contracts/navigation-bar/#add-a-bottomaccessory', 'IOSTabAccessoryPlacement'],
    ['behavior', '/contracts/navigation-bar/#configure-navigationdestination', 'IOSNavigationBarBadgeAppearance NavigationBarBadgeAppearance'],
    ['behavior', '/contracts/navigation-bar/#use-iosnavigationbaroptions', 'IOSNavigationBarAppearance IOSNavigationBarThemeData'],
    ['try', '/contracts/navigation-bar/#style-the-android-bar', 'NavigationBarTheme NavigationBarThemeData NavigationDestinationLabelBehavior AndroidNavigationBarAppearance AndroidNavigationBarLabelStyle AndroidNavigationBarExpandedIndicatorWidth'],
    ['try', '/contracts/navigation-bar/#group-and-customize-tabs-on-ipad', 'IOSNavigationSidebarGroup IOSNavigationSidebarSection IOSNavigationBarCustomization IOSTabCustomization IOSTabCustomizationPlacement'],
  ]],
  ['Routes and sheets', 'Native navigation; Experimental native sheet configuration; Router diagnostics', [
    ['try', '/contracts/native-dialogs/#present-a-native-alert', 'AlertDialog AlertDialogAction showDialog'],
    ['behavior', '/contracts/native-dialogs/#configure-platform-action-roles', 'AlertDialogActionStyle AndroidAlertDialogButton IOSAlertDialogAction AndroidAlertDialogAction'],
    ['behavior', '/contracts/native-dialogs/#native-prompts-and-choices', 'AlertDialogField AlertDialogSubmission AndroidAlertDialogOptions AndroidAlertDismissal AndroidAlertListMode'],
    ['behavior', '/contracts/native-dialogs/#live-stock-updates', 'AlertDialogController'],
    ['behavior', '/contracts/native-dialogs/#present-retained-content', 'isDialogSupported'],
    ['try', '/navigation/#push-a-page-and-return-a-result', 'Navigator NavigatorState Route RouteSettings NativePageRoute'],
    ['try', '/navigation/#open-a-route-by-location', 'NativeRoute NativeRouteState Router'],
    ['try', '/contracts/native-sheets/#open-a-sheet-and-return-a-result', 'NavigationPresentation'],
    ['try', '/contracts/native-sheets/#ios-options-and-versions', 'IOSSheetOptions IOSSheetDetent'],
    ['try', '/contracts/native-sheets/#android-options', 'AndroidSheetOptions AndroidSheetState AndroidSheetStop'],
    ['try', '/contracts/router-policy/#try-the-signed-out-flow', 'RouteGuard'],
    ['behavior', '/contracts/router-policy/#inspect-route-policy-failures', 'RouterPolicyException RouterPolicyFailureReason'],
    ['extension', '/contracts/router/#observe-committed-pages-with-a-routerdriver', 'RouterDriver RouterConfiguration RouterEntry RouterSnapshot RouterIntent RouterIntentKind NavigationPage'],
  ]],
  ['Additional framework APIs', 'Layout; Native controls; Theme foundation', [
    ['behavior', '/api/#find-a-starting-point', 'AnimatedAlign AnimatedContainer AnimatedPadding AnimatedPositioned AnimatedPositionedDirectional AspectRatio ButtonThemeData Divider DividerTheme DividerThemeData VerticalDivider FractionallySizedBox GlassForegroundTransition GlassTransition IOSListTileStyle IOSListViewStyle IOSTextStyle ListTile PageController PageView GroupedListThemeData Section Wrap WrapAlignment WrapCrossAlignment'],
  ]],
  ['Theme and colors', 'Phase 15A: theme foundation; Material 3 Expressive foundation', [
    ['try', '/theming/#supply-light-and-dark-themes', 'Theme ThemeData ThemeMode Brightness Color ColorScheme Colors'],
    ['try', '/colors/#choose-the-native-source', 'ColorSpace IOSSystemColor AndroidSystemColor AndroidColorAppearance AndroidSystemPalette AndroidSystemShade AndroidThemeColor resolveColor ColorSwatch MaterialColor MaterialAccentColor'],
    ['behavior', '/contracts/semantic-theme/#apply-a-light-and-a-dark-palette', 'DynamicSchemeVariant'],
    ['try', '/theming/#style-a-component', 'AppBarTheme AppBarThemeData AndroidAppBarThemeData IconThemeData'],
  ]],
];

const options = [
  ['try', '/colors/#choose-the-native-source', 'Color.iosSystem Color.androidSystem Color.androidPalette Color.androidTheme'],
  ['try', '/colors/#floating-point-and-wide-gamut-values', 'Color.from Color.fromARGB Color.fromRGBO Color.withValues Color.toARGB32'],
  ['try', '/contracts/router-policy/#redirect-before-opening-a-page', 'Router.guard NativeRoute.guard'],
  ['try', '/theming/#use-android-system-colors', 'ThemeData.useSystemColors'],
  ['try', '/contracts/native-sheets/#ios-options-and-versions', 'IOSSheetDetent.content Navigator.supportsIOSSheetContentDetentOf'],
  ['try', '/contracts/native-sheets/#android-options', 'AndroidSheetOptions.stops AndroidSheetOptions.initialStop AndroidSheetStop.height AndroidSheetStop.fraction Navigator.supportsAndroidSheetStopsOf'],
  ['try', '/contracts/native-sheets/#configure-each-platform', 'NavigationPresentation.sheet'],
  ['behavior', '/navigation/#adjust-android-appbar-padding', 'AndroidAppBarStyle.startPadding AndroidAppBarStyle.endPadding'],
  ['try', '/contracts/navigation-bar/#choose-selection-and-back-behavior', 'NavigationBar.selectedIndex NavigationBar.onDestinationSelected NavigationShell.builder NavigationShell.goBranch NavigationShell.currentIndex'],
  ['try', '/contracts/navigation-bar/#configure-navigationdestination', 'NavigationDestination.enabled NavigationDestination.selectedIcon NavigationDestination.badge NavigationDestination.tooltip IOSNavigationBarOptions.badgeAppearance'],
  ['try', '/contracts/navigation-bar/#use-navigationdestinationsearch', 'NavigationDestination.search'],
  ['try', '/tabs/#browse-before-opening-the-native-search-editor', 'IOSNavigationBarOptions.automaticallyActivatesSearch'],
  ['behavior', '/contracts/navigation-bar/#use-iosnavigationbaroptions', 'NavigationBar.ios IOSNavigationBarOptions.mode IOSNavigationBarOptions.minimizeBehavior IOSNavigationBarOptions.prominentDestinationIndex'],
  ['try', '/contracts/navigation-bar/#add-a-bottomaccessory', 'IOSNavigationBarOptions.bottomAccessory'],
  ['try', '/contracts/navigation-bar/#style-the-android-bar', 'NavigationBarThemeData.android NavigationBar.height NavigationBar.labelBehavior NavigationBar.backgroundColor NavigationBar.elevation NavigationBar.indicatorColor NavigationBar.maintainBottomViewPadding'],
  ['behavior', '/contracts/navigation-bar/#style-the-android-bar', 'AndroidNavigationBarAppearance.indicatorShape AndroidNavigationBarAppearance.mirrorIndicatorShapeInRtl AndroidNavigationBarAppearance.rippleColor AndroidNavigationBarAppearance.activeLabelStyle AndroidNavigationBarAppearance.inactiveLabelStyle AndroidNavigationBarAppearance.iconColor AndroidNavigationBarAppearance.labelColor AndroidNavigationBarAppearance.iconSize AndroidNavigationBarAppearance.shadowColor AndroidNavigationBarAppearance.indicatorWidth AndroidNavigationBarAppearance.indicatorHeight AndroidNavigationBarAppearance.indicatorHorizontalMargin AndroidNavigationBarAppearance.itemPaddingTop AndroidNavigationBarAppearance.itemPaddingBottom AndroidNavigationBarAppearance.labelMaxLines'],
  ['try', '/contracts/navigation-bar/#group-and-customize-tabs-on-ipad', 'IOSNavigationBarOptions.sidebarGroup IOSNavigationBarOptions.customization IOSNavigationSidebarGroup.shouldSelectSection IOSNavigationBarCustomization.reorderGroup IOSNavigationSidebarSection.allowsHiding IOSNavigationSidebarSection.hiddenByDefault'],
  ['try', '/scrolling/#choose-a-scroll-view', 'ListView.builder GridView.builder'],
  ['try', '/scrolling/#anchor-a-message-thread-and-reorder-variable-height-rows', 'ListView.custom ScrollView.keepsEndVisible'],
  ['behavior', '/scrolling/#choose-a-grid-or-child-delegate', 'ListView.separated GridView.custom GridView.count GridView.extent'],
  ['try', '/text-and-images/#load-a-bundled-image', 'Image.asset Image.frameBuilder Image.errorBuilder'],
  ['try', '/text-and-images/#keep-the-layout-steady-during-loading', 'Image.network'],
  ['try', '/text-and-images/#choose-display-text-or-selectable-text', 'Text.rich'],
  ['try', '/forms/#restore-a-draft-and-select-part-of-it', 'SelectableText.rich TextEditingController.value'],
  ['try', '/forms/#move-focus-deliberately', 'FocusNode.requestFocus TextField.onSubmitted TextField.onChanged'],
  ['try', '/navigation/#receive-links-from-the-operating-system', 'NativeApp.router'],
  ['try', '/navigation/#push-a-page-and-return-a-result', 'Navigator.push Navigator.pop Navigator.canPop'],
  ['behavior', '/contracts/router/#choose-what-back-should-do', 'Navigator.goPath Navigator.pushPath Navigator.replacePath Navigator.goNamed Navigator.pushNamed Navigator.replaceNamed'],
  ['try', '/text-and-images/#copy-a-value-with-clipboard', 'Clipboard.setData Clipboard.getData Clipboard.hasStrings'],
  ['try', '/theming/#apply-a-widgetstateproperty-to-a-button', 'WidgetStateProperty.fromMap'],
  ['try', '/actions/#choose-a-native-button-variant', 'FilledButton.icon FilledButton.tonal FilledButton.tonalIcon OutlinedButton.icon ElevatedButton.icon'],
  ['behavior', '/theming/#apply-a-widgetstateproperty-to-a-button', 'ThemeData.filledButtonTheme ThemeData.outlinedButtonTheme ThemeData.elevatedButtonTheme'],
  ['try', '/theming/#decorate-and-transform-a-card', 'Transform.rotate'],
  ['behavior', '/theming/#choose-a-decoration-option', 'Transform.scale Transform.translate'],
  ['try', '/forms/#edit-secrets-and-notes', 'TextField.obscureText TextField.minLines TextField.maxLines InputDecoration.border'],
  ['behavior', '/contracts/text-input/#change-selection-and-editing-values', 'TextSelection.collapsed'],
  ['try', '/contracts/native-menus/#open-a-menu-from-the-toolbar', 'MenuAnchor.toolbar'],
  ['try', '/contracts/native-menus/#choose-a-fallback', 'MenuAnchor.isSupported'],
  ['try', '/contracts/circular-progress/#show-a-known-amount', 'CircularProgressIndicator.value CircularProgressIndicator.androidVariant CircularProgressIndicator.iosStyle'],
  ['try', '/navigation/#choose-appbar-title-and-actions', 'AppBar.titleSize AppBar.ios AppBar.android'],
  ['behavior', '/navigation/#choose-appbar-title-and-actions', 'AppBar.centerTitle AppBar.subtitle'],
  ['try', '/actions/#group-toolbar-actions-and-style-standalone-buttons', 'IOSAppBarStyle.actionGroups'],
  ['try', '/search/#search-titles-and-select-a-result', 'AppBar.search AppBarSearch.resultsBuilder'],
  ['behavior', '/search/#decide-how-long-results-live', 'AppBarSearch.retainResultsOnClose'],
  ['try', '/scrolling/#use-a-scroll-controller-to-return-to-top', 'ScrollController.animateTo ScrollController.jumpTo ScrollController.hasClients'],
];

const unavailable = [
  ['unavailable', '/api/#find-a-starting-point', 'Button AnimatedSize ButtonSegment LinearProgressIndicator DayPeriod TimeOfDay isTimePickerSupported showTimePicker isDatePickerSupported showDatePicker RefreshController RefreshIndicator SegmentedButton Slider'],
  ['unavailable', '/text-and-images/#check-image-and-text-limits', 'Image.file Image.memory Image.loadingBuilder'],
  ['unavailable', '/theming/#choose-a-decoration-option', 'ClipPath'],
  ['unavailable', '/search/#choose-how-search-opens', 'SearchBar'],
];

const labels = {
  try: 'Try it in context',
  behavior: 'Behavior and options',
  extension: 'Extension surface',
  legacy: 'Legacy export',
  unavailable: 'Unavailable from the application import',
};

const rowsFor = (entries) => entries.flatMap(([coverage, url, contents]) =>
  contents.trim().split(/\s+/).map((name) => ({name, coverage, url})));

export function applicationUsage(read, apiItems, renderMembers) {
  const declared = new Set([...read('packages/natively/lib/natively.dart')
    .matchAll(/\bexport\s+['"][^'"]+['"]\s+show\s+([^;]+);/g)]
    .flatMap(([, names]) => names.match(/\w+/g)));
  const sections = groups.map(([title, ledger, entries]) => ({title, ledger, rows: rowsFor(entries)}));
  const entries = sections.flatMap(({rows}) => rows);
  const names = new Set(entries.map(({name}) => name));
  const missing = [...declared].filter((name) => !names.has(name));
  const extra = [...names].filter((name) => !declared.has(name));
  if (missing.length || extra.length || names.size !== entries.length) {
    throw new Error(`Application usage coverage mismatch. Missing: ${missing.join(', ')}. Unknown: ${extra.join(', ')}. Duplicate names: ${entries.length - names.size}.`);
  }

  const optionRows = rowsFor(options);
  if (apiItems.length) {
    const documented = new Set(apiItems.filter(({enclosedBy}) => enclosedBy?.kind === 9).map(({name}) => name));
    if (documented.size !== declared.size || [...declared].some((name) => !documented.has(name))) {
      throw new Error('Application export list differs from the Dartdoc top-level inventory. Review the usage index.');
    }
    const members = new Set(apiItems.flatMap(({name, qualifiedName}) => [name, qualifiedName.slice('natively.'.length)]));
    const missingOptions = optionRows.filter(({name}) => !members.has(name));
    if (missingOptions.length) throw new Error(`Unknown application options: ${missingOptions.map(({name}) => name).join(', ')}`);
  }

  const unavailableRows = rowsFor(unavailable);
  const members = renderMembers({entries, options: optionRows});
  const results = [...entries, ...optionRows, ...unavailableRows].map(({name, coverage, url}) => {
    const label = coverage === 'try' || coverage === 'behavior' ? 'Usage' : 'Coverage';
    return [`${name} · ${label}`, url, label, labels[coverage]];
  });
  const inventory = [...sections,
    {title: 'Common methods and options', rows: optionRows},
    {title: 'Features outside the application import', rows: unavailableRows},
  ].map(({title, rows}) => {
    const lines = rows.map(({name, coverage, url}) => {
      const memberUrl = members?.urls.get(name);
      return `| [\`${name}\`](${url}) | ${labels[coverage]} |${members ? ` ${memberUrl ? `[Options](${memberUrl})` : ''} |` : ''}`;
    });
    const columns = members ? ' Options |' : '';
    return `## ${title}\n\n| API | Coverage |${columns}\n| --- | --- |${members ? ' --- |' : ''}\n${lines.join('\n')}`;
  }).join('\n\n');
  const testInventory = members ? `\n\n## Testing and integration import\n\nUse these with [the headless test walkthrough](/test-your-app/#replace-a-service-in-a-headless-test).\n\n${members.testRows.map(([name, url]) => `- [\`${name}\`](${url})`).join('\n')}` : '';
  return {results, members, markdown: inventory + testInventory};
}

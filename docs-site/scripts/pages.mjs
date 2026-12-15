const guide = (slug, title, description, category, {wideArticle = false} = {}) => ({
  url: `/${slug}/`,
  source: `docs-site/pages/${slug === 'getting-started' ? 'start' : slug}.md`,
  title,
  description,
  category,
  wideArticle,
});

const topic = (slug, title, description, category, anchorAliases) => ({
  url: `/contracts/${slug}/`,
  source: `docs-site/pages/reference/${slug}.md`,
  title,
  description,
  category,
  kind: 'Reference',
  anchorAliases,
});

export const home = {url: '/', title: 'Overview', category: 'Start here'};
export const reference = {
  url: '/contracts/',
  title: 'App reference',
  description: 'Look up widget behavior, platform requirements, and CLI commands.',
};
export const guides = [
  guide('getting-started', 'Getting started', 'Build a native Counter app in Dart and update it with hot reload.', 'Start here'),
  guide('concepts', 'Core concepts', 'Understand widget identity, Dart layout and native interaction.', 'Build an app'),
  guide('widgets', 'Widgets & layout', 'Build a contact row and learn how space, alignment and constraints shape a screen.', 'Build an app', {wideArticle: true}),
  guide('adaptive-layout', 'Adaptive screens', 'Use window width, safe areas, and reading direction to lay out a screen.', 'Build an app'),
  guide('scrolling', 'Lists & scrolling', 'Build long lists, control scroll position, and work with native insets.', 'Build an app'),
  guide('text-and-images', 'Text & images', 'Load a bundled image, show a fallback, and let users select and copy text.', 'Build an app'),
  guide('colors', 'Native and numeric colors', 'Use UIKit colors, Android system palettes and native theme colors with explicit cross-platform fallbacks.', 'Build an app'),
  guide('theming', 'Theming', 'Set up light and dark palettes and style individual controls.', 'Build an app'),
  guide('forms', 'Text entry & validation', 'Build a profile form with native fields, keyboard actions, and validation.', 'Add behavior'),
  guide('actions', 'Buttons, menus & progress', 'Add native actions and give people feedback while work runs.', 'Add behavior'),
  guide('search', 'In-app search', 'Use the native AppBar search entry to filter and select results.', 'Add behavior'),
  guide('navigation', 'Navigation', 'Open pages and paths, receive links, and choose a presentation.', 'Add behavior'),
  guide('tabs', 'Navigation tabs', 'Preserve state across tabs and choose when to keep independent history.', 'Add behavior'),
  guide('test-your-app', 'Test your app', 'Check Dart logic and exercise native behavior on the platforms you ship.', 'Verify your app', {wideArticle: true}),
  guide('compatibility', 'Platform & versions', 'Check feature status, OS behavior and SDK requirements.', 'Look up'),
  guide('api', 'API reference', 'Look up application types, constructors and methods.', 'Look up'),
];

export const topics = [
  topic('layout', 'Layout and constraints', 'Size and place widgets, then diagnose overflow and scrolling issues.', 'Build screens', {
    status: 'fundamental-rule',
    boxconstraints: 'fundamental-rule',
    'constraint-satisfaction': 'fundamental-rule',
    'tight-constraints': 'fundamental-rule',
    'loose-constraints': 'fundamental-rule',
    'constrain-operation': 'fundamental-rule',
    'parent-positioning': 'fundamental-rule',
    'layout-is-not-rendering': 'why-a-widget-is-a-different-size',
    'row-and-column': 'share-space-in-a-row-or-column',
    flex: 'share-space-in-a-row-or-column',
    'android-sheet-layout': 'fit-content-in-a-sheet',
  }),
  topic('reconciliation', 'Widget state and keys', 'Keep state with the right item when a screen rebuilds or a list reorders.', 'Build screens'),
  topic('text-input', 'Text input', 'Read text, manage focus and keep the active field visible.', 'Build screens', {
    purpose: 'read-and-update-text',
    status: 'read-and-update-text',
  }),
  topic('runtime-lifecycle', 'Reload and app errors', 'Choose reload or restart and find errors during development.', 'Build screens', {
    purpose: 'reload-or-restart',
  }),
  topic('semantic-theme', 'Color roles', 'Choose palette colors for surfaces, text and interactive elements.', 'Build screens'),
  topic('native-menus', 'Native menus', 'Open a menu and choose a fallback for older iOS versions.', 'Build screens', {
    'ios16173-flat-action-fallback--approved-8-november-amendment': 'choose-a-fallback',
  }),
  topic('circular-progress', 'Circular progress', 'Show progress with the controls available on iOS and Android.', 'Build screens'),
  topic('navigation-bar', 'Navigation bars', 'Switch tabs and choose a layout for phone and tablet.', 'Navigate', {
    'ios-presentation-with-an-app-owned-indexedstack': 'keep-tab-content-mounted',
    'ios-presentation-with-a-navigationshell': 'choose-where-tabs-appear',
    'paired-uikit-presentation-and-scroll-minimization': 'choose-where-tabs-appear',
  }),
  {
    ...topic('native-dialogs', 'Native dialogs', 'Present a native alert, declare actions, and handle typed results.', 'Navigate'),
    source: 'packages/natively/doc/native_dialogs.md',
  },
  topic('native-sheets', 'Modal sheets', 'Open a modal bottom sheet, return a result, and choose its size on iOS and Android.', 'Navigate', {
    'routed-and-imperative-example': 'open-a-sheet-and-return-a-result',
    'configuration-lifetime': 'change-options',
    'design-accessibility-and-adaptive-layout': 'make-sheet-content-scrollable',
    'excluded-and-deferred-capabilities': 'choose-a-different-presentation',
    'migration-and-host-compatibility': 'choose-a-different-presentation',
  }),
  topic('router', 'Paths and route parameters', 'Match a path to a screen and decide whether Back should return to the current screen.', 'Navigate'),
  topic('router-policy', 'Route guards', 'Allow a path or send a user to another screen before it opens.', 'Navigate'),
  topic('supported-surface', 'Feature availability', 'Check which features and platform options are available.', 'Set up and troubleshoot', {
    'managed-ios-primary-scroll-2026-10-13': 'scrolling-and-keyboard',
    'phase-12-native-read-only-text-selection-and-clipboard-support': 'text-and-images',
    'reusable-static-image-composition-7-november-2026': 'text-and-images',
    'experimental-appbar-title-sizes--adr-0042': 'navigation-and-sheets',
    'native-navigation--accepted-experimental-phase-14-subset': 'navigation-and-sheets',
    'phase-15a-stage-1-theme-foundation': 'appearance',
  }),
  topic('cli', 'CLI commands', 'Create a project, run on a device, and build an app.', 'Set up and troubleshoot', {
    'create-resolve-run-and-build': 'create-and-run-a-project',
  }),
  topic('compatibility', 'Move from Flutter', 'Check which familiar widgets and packages you can carry across.', 'Set up and troubleshoot'),
  topic('api-usage', 'Find usage by API name', 'Find examples, platform behavior, and coverage for the application API.', 'Set up and troubleshoot'),
  topic('toolchain', 'SDK and tools', 'Check which Dart and platform tools to install.', 'Set up and troubleshoot'),
];

export const topicCategories = ['Build screens', 'Navigate', 'Set up and troubleshoot'];

export const redirects = {
  '/contracts/developer-guide/': '/getting-started/',
  '/contracts/compatibility-baseline/': '/compatibility/#match-the-sdk-and-hosts',
  '/contracts/api-fidelity/': '/api/',
};

export const quickStart = `export PATH="$PWD/bin:$PATH"
cd ..
natively create "My Counter"
cd "My Counter"
natively pub get
natively devices`;

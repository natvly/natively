# ADR-0060 · Application NavigationBar theme

Status: approved for implementation in coordinating review on 26 November 2026.

`ThemeData.navigationBarTheme` supplies the application component theme for
standalone and paired NavigationBar. The constructor defaults to an empty
`NavigationBarThemeData`. The field participates in value equality, hashing and
`copyWith`. A null copy argument retains the existing value. An empty value sets
the empty component theme.

The nearest `NavigationBarTheme` replaces the application component theme as a
complete value. An empty local theme therefore shields the application value.
Removing that scope restores application lookup. Explicit bar properties keep
their precedence. Each remaining field follows its existing native and semantic
defaults, including the platform capability requirements for
`NavigationBarThemeData.android`. Both modes use the same Dart resolution path.

Dart owns dependency tracking and resolved declarations. Add one aspect to the
existing inherited Theme. Subscribe to it only when resolving the application
component theme. The existing data and label enum are shared by Theme and the
NavigationBar declaration. Preserve public exports. The current host styles,
measurement inputs, wire format, and native ownership apply without extension.

The Flutter 3.47.2 / Dart 3.13.2 baseline at
`d3b14c876900e553bc736ca19295fc09e3853e8e` establishes the component lookup,
constructor default and copy semantics. This narrowly admits the application
property for already-supported fields. Flutter's theme interpolation,
diagnostics and other Material-only component settings retain their previous
classification.

[Flutter navigation bar theme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar_theme.dart)
· [Flutter ThemeData](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/theme_data.dart)

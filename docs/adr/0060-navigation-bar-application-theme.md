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

## Shared badge and UIKit paint

Approved for implementation in coordinating review on 27 November 2026.

Add `NavigationBarThemeData.badgeAppearance` with a
`NavigationBarBadgeAppearance(backgroundColor:, foregroundColor:)`
value. Both standalone and paired bars resolve that value once through
the existing component theme lookup. The prior
`IOSNavigationBarBadgeAppearance` name remains a source-compatible name
for that value. Android and iOS use the shared colors on their respective
supported backings. This addition does not change the application color
scheme.

Add `NavigationBarThemeData.ios` with
`IOSNavigationBarThemeData(standardAppearance:, scrollEdgeAppearance:)`,
using the existing `IOSNavigationBarAppearance` values for surface and
separator paint. Navigation behavior remains on `IOSNavigationBarOptions`.
Each non-null per-bar UIKit appearance value takes precedence as a whole
over the matching resolved theme value. An explicit empty value requests
native defaults. A missing channel in a chosen value follows its existing
platform default. The nearest component theme still replaces the
application component theme as a whole. A newly constructed theme clears
overrides, while `copyWith` retains the value for null arguments.

UIKit uses its existing badge and bar appearance capabilities and bytes.
It paints badges on verified UITabBarItem-backed strips, including the
ordinary standalone iPhone controller described below. Search, the sidebar
and the modern paired UITab presentation retain native badge paint. The
existing iOS 18 visible bottom-bar restrictions apply to standard paint
and to paired scroll-edge paint. The theme does not activate any native
controller or select a presentation.

Android extends its existing navigation options tier to version 6. The
optional Android top-level `androidBadgeAppearance` object accompanies
version 6 and has at least one of `backgroundColor` or `foregroundColor`,
encoded as unsigned ARGB32 integers. Version 6 can stand alone or carry the
existing Android appearance fields. Omission of the paint keeps version 1–5
encoding unchanged. Older hosts omit the new paint while retaining the
previous appearance tiers. Native Material items and badge values remain
in place during paint updates. Resolve each absent Android channel from its
existing error/onError palette role or the Material default. Recompute both
channels on clear or a semantic/theme change. A dot has no text.

Live badge updates passed in both compositions on iOS 26.4 and Android
API 37. The iOS 27.1 UITabBarItem-backed standalone bar painted the
override while the paired UITab presentation kept native paint. An
Android capability 5 host retained its existing badge paint and tab
selection when running the new Dart declaration. Conformance tests
cover iOS 18 standard and paired scroll-edge packets, empty local
scopes, explicit UIKit overrides, and Android tier composition.
The iOS 18 theme path was checked at the descriptor boundary in this run.

### Ordinary controller-backed iPhone strip

On iOS 27 and later, a standalone route's automatic iPhone bottom strip
can expose ordinary `UITab` panes as the actual `UITabBarItem` objects in
the controller's public `tabBar.items`. The route-local controller uses
the existing retained per-item styling when the presented list matches
the authored pane items by identity and order. It restores defaults on
departure from that backing or controller detachment. Search, explicit
presentation modes, prominence and sidebar customization keep their
existing appearance behavior. Badge values and selection stay under
the same UIKit owner. No payload or capability changes.

A stock iPhone 18 Pro Max simulator on iOS 27.0 (24A434) rendered
background-only, foreground-only, both, and exact native reset on the
retained item with a real UIKit accessory and scroll minimization.
Setting whole-bar appearances held stale paint on that same controller.

# NavigationBar Flutter API audit

## Complete pinned Flutter API audit

Flutter 3.47.2 and Dart 3.13.2 were verified at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Every baseline bar property is
also a constructor parameter except inherited Widget behavior. The Flutter
shape is a baseline only where the native mapping is stated. [NavigationBar
and NavigationDestination source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar.dart)

| Flutter field | Pinned default | Natively classification |
| --- | --- | --- |
| `key` | Null | Admitted ordinary Widget identity. Paired branch keys and selection retain their established contract. |
| `destinations` | Required list of at least two | Admitted two through five valid destination declarations. Arbitrary Widget slots and additional desktop/overflow labels need another native mapping. |
| `selectedIndex` | 0 | Admitted. Standalone UIKit owns immediate user selection. Android and the paired controller use app commitment. |
| `onDestinationSelected` | Null | Admitted. A tap or reselect emits one intent when enabled. Programmatic assignment emits none. |
| `animationDuration` | Effective 500 ms | Outside admission. UIKit and MDC own the activation motion. No per-transition native duration option with matching semantics was identified. |
| `backgroundColor` | Theme, then Material 3 surfaceContainer | Admitted Android tint using the retained MDC view. App palette and current native appearance provide defaults. UIKit keeps its system surface. |
| `elevation` | Theme, then Material 3 3 dp | Admitted as native Android elevation. UIKit keeps native depth and material. |
| `shadowColor` | Theme, then transparent | Admitted as a scoped native outline shadow on Android API 28 and later through the Android appearance declaration. Earlier Android and UIKit use native defaults. |
| `surfaceTintColor` | Theme, then transparent in Material 3 | Outside admission. Flutter's explicit elevation tint overlay has no equivalent per-bar UIKit mapping. Android MaterialShapeDrawable uses its theme elevation overlay. |
| `indicatorColor` | Theme, then Material 3 secondaryContainer | Admitted Android active indicator color. UIKit keeps the system selection surface. |
| `indicatorShape` | Theme, then Material 3 StadiumBorder | Admitted as a scoped Android stadium or resolved corner radii. The full Flutter ShapeBorder family and the UIKit selection surface are outside this mapping. |
| `height` | Theme, then 80 | Admitted standalone Android preferred content height, respecting Material's measured minimum and parent constraints. Paired geometry and UIKit retain their existing native policies. |
| `labelBehavior` | Theme, then alwaysShow | Admitted Android alwaysShow, alwaysHide and onlyShowSelected. Null preserves MDC automatic behavior. UIKit preserves native label policy and accessibility names. |
| `overlayColor` | Theme, then InkWell's Material state colors | Admitted as scoped native Android ripple colors for the documented states. UIKit keeps native focus and press treatment. |
| `labelTextStyle` | Theme, then Material 3 labelMedium with onSurface (selected), onSurfaceVariant (ordinary) or onSurfaceVariant at 38% (disabled) | Admitted as resource-backed Android active and inactive label styles and native color states. Arbitrary Dart font metrics remain outside the mapping. |
| `labelPadding` | Theme, then 4 logical pixels of top padding | Outside admission. MDC bar paddings and icon spacing configure different native geometry. UIKit controls its label placement. |
| `maintainBottomViewPadding` | False | Admitted standalone Android using local MediaQuery.viewPadding when requested. Effective local padding remains the default. Paired and UIKit viewports keep native keyboard/inset policy. |

| Flutter destination field | Pinned default | Natively classification |
| --- | --- | --- |
| `key` | Null | Admitted ordinary Widget declaration. Native item identity follows the retained slot. |
| `icon` | Required Widget | Admitted default-styled adaptive Material font glyph and SF Symbol. Arbitrary composed widgets, independent per-item icon metrics and non-native rendering are outside the admitted form. |
| `selectedIcon` | Null reuses the ordinary icon | Admitted with the same native constraints, including iOS 26.0 committed-image fallback and UIKit's reserved Search role appearance. |
| `label` | Required String | Admitted nonempty label for native title and accessible name. |
| `tooltip` | Null uses label, empty suppresses | Admitted Android with the pinned distinctions. UIKit retains current native behavior and naming. |
| `enabled` | True | Admitted in both modes, including the ordinary Search fallback. User attempts are gated. Programmatic selection and the active branch remain valid when disabled. |

Flutter's `NavigationBarTheme` takes `key`, required `data` and required
`child`, exposes `data`, and offers `of`, `wrap` and inherited update
notification. Natively admits these contracts for the scoped subset.
All pinned `NavigationBarThemeData` fields default to null. Its `height`,
`backgroundColor`, `elevation`, `indicatorColor` and `labelBehavior` are
admitted as above. `shadowColor`, `surfaceTintColor`, `indicatorShape`,
`labelTextStyle`, `overlayColor` and `labelPadding` follow the corresponding
decisions above. The scoped Android appearance exposes bar-level icon size
and stateful tint for part of Flutter's `iconTheme` surface. The pinned Material 3 default is 24 logical
pixels with onSecondaryContainer when selected, onSurfaceVariant otherwise,
and onSurfaceVariant at 38% when disabled. Arbitrary per-state size and iOS
item layout require a defined native boundary. Admitted data supports value
equality, hashing and `copyWith`. Flutter's interpolated theme `lerp` and
diagnostic properties are outside this native appearance slice.
[Pinned theme source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar_theme.dart)

Flutter does not declare a NavigationDestination badge property. It can
compose the Flutter Badge widget in its arbitrary icon slot. Native tab
badges use existing native item overlays. The admitted Natively extension
maps null to removal, an empty string to a dot and all other strings to
native text, including the distinction between `'4'` and `'04'`. This also
applies to the genuine UIKit Search item. UIKit owns its clipping and the
tested accessibility title remains “Search”.

[Native mapping](../NAVIGATION_BAR.md) · [Application theme decision](../adr/0060-navigation-bar-application-theme.md)

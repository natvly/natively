# Phase 15 AppBar release readiness

Flutter source checked at `d3b14c876900e553bc736ca19295fc09e3853e8e`
(Flutter 3.47.2 / Dart 3.13.2). The public APIs here are native AppBar
configuration and component defaults. Platform-dependent fitting, scroll
ownership, material, accessibility and navigation remain native.
[Flutter AppBar source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart).

## AppBar constructor inventory

| Pinned entries | Phase 15 classification and boundary |
| --- | --- |
| `key`, `title`, `actions`, `leading` | Experimental. Stable keyed lifecycle. The admitted native title/action/subtree rules apply. Whole arbitrary Flutter widget chrome is outside ADR-0045. |
| `automaticallyImplyLeading` | Experimental. Nearest native navigation stack supplies Back or Up. Drawer/close inference remains outside this composition. |
| `centerTitle` | Experimental. Nullable compact placement. Android honors the explicit platform override. UIKit uses its supported navigator/browser placement and owns fitting. |
| `toolbarHeight` | Experimental. Explicit standard Android static geometry. UIKit and expanded presentation own height. |
| `backgroundColor`, `foregroundColor`, `shadowColor` | Experimental native paint on both platforms. UIKit retains the modern expanded edge background. Android API 28+ colors existing outline shadows. |
| `titleTextStyle` | Experimental native plain-label subset in ADR-0063. Explicit child styling and composed content retain their owners. |
| `elevation` | Experimental on the standard static Android bar. A finite nonnegative dp override can take its value from the component theme. Explicit zero suppresses elevation and omission restores native elevation. UIKit, older hosts, expanded, Search and custom leading hosts retain native elevation. |
| `scrolledUnderElevation` | Experimental on Android medium/large bars with one visible primary vertical scroll view, using paint capability 3. Material owns the lifted state, animation and resting value. Standard bars, Search, UIKit and earlier hosts keep native defaults. |
| `titleSpacing`, `actionsPadding` | Experimental on standard Android AppBars with intrinsic capability 7. They independently set native title margins and trailing menu spacing, including RTL and fitting. UIKit, expanded bars and earlier hosts retain native placement. |
| `toolbarTextStyle`, `iconTheme`, `actionsIconTheme` | Experimental native defaults for hosted plain labels and projected glyphs. Icon theme admits size and color. Explicit item styles, composed content, Search and implied native Back retain their styling owners. |
| `bottom`, `flexibleSpace` | Deferred native tab/collapsing-composition scope. Full Flutter children in those native slots need separate admission. |
| `notificationPredicate` | Unadmitted arbitrary Dart event filtering. The existing selected primary scroll owns the native association. |
| `systemOverlayStyle` | Unadmitted full-window overlay object. The experimental Natively `statusBarIconBrightness` preference applies only to status icons on ordinary full-window pages with participating Android roots. |
| `leadingWidth`, `primary` | Unadmitted explicit width and inset ownership. Leading fitting belongs to the platform. The existing Scaffold and navigation controller own top insets. |
| `automaticallyImplyActions` | Unadmitted end-drawer inference. |
| `surfaceTintColor`, `shape`, `toolbarOpacity`, `bottomOpacity` | Unadmitted Flutter compositing and shape contracts. The stock native bar owns drawing and transitions. |
| `excludeHeaderSemantics`, `useDefaultSemanticsOrder` | Unadmitted native accessibility role/order replacement. |
| `forceMaterialTransparency`, `clipBehavior`, `animateColor` | Unadmitted Flutter Material/ink, clipping and animation controls. |

`preferredSize` and `preferredHeightFor` remain deferred to the
preferred-size compatibility scope. Native bars use Scaffold's existing
measured or native-owned slots. `createState` has no Natively compatibility
claim.

## AppBarTheme inventory

AppBarThemeData naming, lookup, non-null application default, `copyWith`,
equality and hash follow the app component pattern. The local data scope,
key, child, `of`, `wrap`, and notification follow the existing inherited
widget pattern. The deprecated Flutter `color` alias and property-bearing
legacy `AppBarTheme` constructor are unadmitted. Use the typed `data` form.
`lerp` and diagnostic properties are deferred to framework theme
interpolation and diagnostic scopes. A Flutter `InheritedTheme` capture
contract remains deferred. Each remaining theme property carries the AppBar
classification above.
[Flutter AppBarTheme source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar_theme.dart).

Natively extensions are listed in ADR-0063. The local component scope
replaces the application component value while leaving the current
ColorScheme available for independent omitted paint. It does not supply
a route, title, subtitle, leading/action widgets, Search controller,
Back behavior, or an expanded title mode.

## Release checks for the component theme

| Evidence | Observed result |
| --- | --- |
| iPhone 18 Pro Max simulator, iOS 27.0 (24A434) | Three public Debug flows passed. The actual large title and subtitle stayed visible at the native expanded edge. An in-place drag collapsed 126.3 pt to 54 pt and reverse restored 126.3 pt. The exact light compact fill and separator rendered, then cleared independently. |
| iPhone 17 Pro Max simulator, iOS 26.4 (23E244) | The three public Debug flows also passed, including normal route, sheet, native Back, retained branch selection and action, repaint and clear, and the full in-place collapse/expand. |
| Pixel 9 Pro Fold emulator, API 37 / MDC 1.14.0 | Public Debug app stayed at one process through light and dark, expanded and collapsed, arbitrary route switches, sheet return, inactive branch mounting, selected branch changes, a retained icon action and clear. Native header bounds changed 509 → 292 → 509 physical pixels. Light fill `#BDE3F7` switched to dark `#482B6C` on the retained compact bar; foreground-only dark reset restored `#111418` and kept the requested title. |
| Android standard elevation, same API 37 emulator | On one public Debug process, 14 dp and an explicit red outline produced 34,000 colored pixels in the 2,000 × 70 px sample beginning below the header at y=292. A pushed static AppBar with explicit zero produced zero colored pixels. Back restored 34,000 pixels. Live zero and omission cleared the shadow. Clearing outline color while elevation remained restored the transparent stock Expressive result, observed independently in the stock Toolbar. Clearing and restoring static background paint changed all 48,400 pixels in the sampled central header. |
| Native UIKit tests | 46 passed, including native route and AppBar item identity, Back-related behavior, independent paint validation and exact native title defaults on clear. |
| Android focused tests | 41 Robolectric API 34 tests passed for measurement, AppBar Search and AppBar subtree. The clean Counter Android build also has an unrelated debug navigation probe requiring `com.natively.probe.ComposedSheet`. The targeted isolated test run excluded that unused debug activity. The public app APK built without any source exclusion. |
| Pinned Dart | 1,522 widget, 191 FFI and 287 Natively tests passed for the initial component theme. The app-facing example analyzed without findings. Current spacing, item defaults and lift checks are recorded below. |

The isolated Android baseline reproduced the retained subtitle bug. A
scalar fallback replaced the stock disabled color state `#611D1B20` with
`#FF49454F`. The fix retains the current stock state list when the
application has no subtitle role. Explicit authored spans remain
authoritative. A separate additive iOS content-tier check reproduced
missing subtitle/placement/Back features and passed on the corrected host
projection.

Accessibility evidence here is the native hierarchy and delivered native
actions. Full spoken VoiceOver/TalkBack, keyboard/focus and physical
earlier-iOS acceptance remain open. Large-title geometry after changing
title mode on a retained route still carries its documented UIKit
limitation. The in-place scroll verification above held the title mode
constant. Sheet implementation changes remain in their separate scope.
Clean Counter packaging for the independent Android navigation probe also
remains open.

[Android compact spacing](android_appbar_compact_spacing_2026-11-28.md)
· [Toolbar item defaults](appbar_action_defaults_2026-11-28.md)
· [Current native option evidence](appbar_native_options_probe_2026-11-28.md).

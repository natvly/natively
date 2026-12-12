# Phase 15A — Stage 1 theme foundation pre-implementation

- Date: 2026-10-09
- Branch: `phase/15-theme-adaptive-design`
- Status: **Stage 1 COMPLETE: approved finite matrix satisfied. Phase 15 and Stages 2/3 remain open.**
- Scope: Stage 1 only. Sections 1–6 preserve the source/platform preflight; Sections 7–9 record the approved contract; the approval and implementation evidence below govern current status.

The existing dependency, scheduling, measurement, reconciliation and native property-update owners are sufficient. The missing system observations require a narrow amendment to the environment ABI accepted by ADR-0016. Mutation ABI v5 must remain unchanged. The original preflight changed only this record. The owner subsequently authorised production Stage 1 in the approval below; implementation/evidence is recorded separately from the preflight findings.

## 1. Authority and evidence

Read the AGENTS required sequence: [README](../../README.md), [project history](../../NATIVELY_CONTEXT.md), [architecture](../../ARCHITECTURE.md), [quality bar](../../QUALITY_BAR.md), [module boundaries](../MODULE_BOUNDARIES.md), [node model](../NODE_MODEL.md), [reconciliation](../RECONCILIATION.md), [layout](../LAYOUT.md), [ABI](../FFI_ABI.md), [native hosts](../NATIVE_HOSTS.md), [testing](../TESTING.md), [compatibility](../COMPATIBILITY.md), and [supported surface](../SUPPORTED_SURFACE.md). The task also uses [Phase 15](../ROADMAP.md#phase-15-theme-and-adaptive-design-systems), [definition of done](../DEFINITION_OF_DONE.md), [implementation gate](../PRE_IMPLEMENTATION_GATE.md), [API fidelity](../API_FIDELITY.md), [compatibility baseline](../COMPATIBILITY_BASELINE.md), [runtime lifecycle](../RUNTIME_LIFECYCLE.md), [platform capabilities](../PLATFORM_CAPABILITIES.md), and [animations](../ANIMATIONS.md).

Relevant accepted ADRs inspected: [0001](../adr/0001-layout-in-dart-no-yoga.md), [0002](../adr/0002-stable-c-abi.md), [0003](../adr/0003-single-mutation-pipeline.md), [0005](../adr/0005-runtime-isolation.md), [0006](../adr/0006-native-first-capability-model.md), [0007](../adr/0007-native-animation-execution.md), [0008](../adr/0008-canonical-application-package-and-composition-root.md), [0012](../adr/0012-native-text-measurement-and-styling.md), [0015](../adr/0015-box-decoration-and-container-composition.md), [0016](../adr/0016-environment-viewport-insets-and-directionality.md), and [0029](../adr/0029-native-app-api-naming.md). The Flutter Zero spike records `GATE: PASSED WITH ACCEPTED LIMITATIONS` in [RESULTS](../../spikes/flutter_zero/RESULTS.md). This satisfies the historical substrate gate, not approval of this proposal.

Flutter API verified: upstream declarations at Flutter **3.47.2**, commit `d3b14c876900e553bc736ca19295fc09e3853e8e`, inspected with the local Git tag; Dart baseline **3.13.2** from the pinned project baseline and CI. The installed default Flutter executable is not the oracle. No Flutter implementation was copied. Sections 1–6 contain preflight inspection evidence. Executed implementation tests and their limits are recorded in Section 11.

## 2. Existing capability inventory and owners (preflight snapshot)

| Requirement | Existing owner and inspected source | Reuse / precise gap |
| --- | --- | --- |
| Theme inheritance and aspect isolation | `framework`: [InheritedModel](../../packages/natively_framework/lib/src/inherited_model.dart), [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart), [BuildContext](../../packages/natively_framework/lib/src/build_context.dart) | Reuse dependency registration, whole-model subscriptions and aspect notifications. `isSupportedAspect` already permits lookup through a nearer provider that does not supply an aspect. No theme dependency graph. |
| System environment observation | `native_model`: [snapshot](../../packages/natively_native_model/lib/src/environment.dart); `ffi`: [codec](../../packages/natively_ffi/lib/src/wire/environment_wire.dart), [bindings](../../packages/natively_ffi/lib/src/transport/bindings.dart); native hosts sample/deduplicate | Viewport, DPR, all existing insets, orientation, direction and scalar text scale exist. Brightness, contrast and motion preference/availability are absent. |
| Environment propagation | `widgets`: [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), [conversion](../../packages/natively_widgets/lib/src/native_environment.dart); composition root: [bootstrap](../../packages/natively/lib/src/bootstrap.dart) | Initial synchronous query and `__natively_environment__` event already reach `NativelySession.updateEnvironment`, root scope, normal rebuild scheduling and granular media dependencies. Extend these owners, including equality, transforms and deduplication. |
| Typography and colour values | `widgets`: [TextStyle](../../packages/natively_widgets/lib/src/text_style.dart), [Text](../../packages/natively_widgets/lib/src/text.dart), attributed text; `foundation`: [Color](../../packages/natively_foundation/lib/src/color.dart), [font types](../../packages/natively_foundation/lib/src/font_types.dart) | Five admitted style fields: colour, size, weight, style, family. Metric identity excludes colour. No Theme, ThemeData, ColorScheme, TextTheme, IconTheme, default-text-style provider, ThemeMode or Brightness type exists. Reuse existing value types; do not add Material typography or a second font resolver. |
| Intrinsic measurement / cache | `layout`: [MeasurementRequest and intrinsic leaf](../../packages/natively_layout/lib/src/intrinsic_measurement.dart), [cache](../../packages/natively_layout/lib/src/measurement_cache.dart); [FFI measurement service](../../packages/natively/lib/src/ffi_measurement_service.dart) | Content, resolved metric style, width, scale and rich metric runs key bounded cache entries. Metric setters mark layout; colour is excluded. Existing iOS/Android `NativelyTextStyleResolver` is shared by measurement and rendering. No theme-wide cache epoch or wholesale eviction. |
| Invalidation and compatible identity | `framework` Element/BuildOwner; `widgets`: [NativeControlElement/root](../../packages/natively_widgets/lib/src/native_control.dart); engine materialisation/diff | Compatible update retains element, layout node and native ID. Property differences mark property work; metrics use `updateLayoutNode`. **Dependency-only `performRebuild` recomputes properties but does not call `updateLayoutNode`**: a future ambient metric read there must also refresh metric inputs. Builder-resolved explicit `Text(style: ...)` already takes the correct compatible update path. |
| Native properties / default restoration | [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt) | Existing `textColor`, font properties and decorated-container background/border properties are sufficient for the proposed slice. Native instances are retained. iOS `textColor` null assigns nil; Android property removal assigns **Color.BLACK**, while recycling separately restores captured text colours. Neither proves restoration to *current* native defaults after appearance changes. |
| Appearance / accessibility callbacks | iOS [Runner controller](../../examples/counter/ios/Runner/AppDelegate.swift) traits + host content-size notification; Android [Activity](../../examples/counter/android/app/src/main/kotlin/com/natively/counter/MainActivity.kt) configuration callback | Hooks already resample environment; absent fields prevent appearance events surviving snapshot deduplication. Contrast/motion listener registration and removal are missing from the environment owner. Android callbacks do not prove retained controls automatically re-resolve themed resources. |
| Application configuration | composition root: [NativeApp](../../packages/natively/lib/src/native_app.dart) | Only `key, home` or `key, router`. Wrap the existing content with theme scope; preserve Navigator/Router unchanged. Application appearance policy belongs here, theme values/lookups in `widgets`, shared Brightness in `foundation`. No new package. |
| Shape, spacing, decoration, component overrides | Existing EdgeInsetsGeometry, Border/BorderSide, BorderRadius, BoxDecoration, Container/Padding, explicit TextStyle | Reuse their admitted mappings and constraints. Stage 1 needs no global button shape/density catalogue. Existing Button exposes only title/onPressed and is documented as an experimental iOS button: app-wide adaptive button/tint promises cannot be inferred from generic host properties. |

Existing abstractions inspected:
- InheritedWidget/InheritedModel, MediaQuery/snapshot/event bridge, NativeApp/root scope.
- TextStyle/Text/attributed text, intrinsic leaf/measurement cache, native style resolvers.
- Element/BuildOwner, NativeControlElement/root, native-state diff and host property/default handling.
- Existing colour, font, inset, border, decoration and component-local properties.

Reason a new abstraction is necessary:
- Only immutable theme configuration and an inherited theme scope have no existing owner. They belong in existing packages and reuse InheritedModel. ThemeMode/Brightness are small verified enum contracts. No scheduler, transport, environment channel, renderer or native ownership system is needed.

## 3. Pinned Flutter API audit and proposed admission

Decision labels here are proposals: **admit** means eligible only after approval and evidence; **defer** names a later subsystem with a native path; **not admitted** means no approved mapping. An omitted Flutter parameter must not be accepted and ignored. Existing supported-surface statuses remain authoritative.

### Contract decisions

| Pinned declaration / complete relevant public surface | Actual upstream semantics | Stage 1 decision |
| --- | --- | --- |
| [Theme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/theme.dart): constructor `key, data, child`; properties `data, child`; `of`, `brightnessOf`, `maybeBrightnessOf` | Nearest inherited theme; `of` also uses Material localisation, Cupertino conversion and Material fallback. Brightness helpers prefer theme, then platform brightness. Theme installs IconTheme and selection/Cupertino defaults. | Admit nearest-scope lookup/inheritance **under NativeTheme naming/data**, with granular native token lookup. Flutter `Theme` type itself not admitted in this slice: Material/Cupertino fallback and selection propagation have no approved mapping. No selection highlight token. |
| [ThemeMode](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app.dart): `system, light, dark` | Application chooses light/dark configuration; system reads platform brightness. `darkTheme` absent falls back to `theme`; high-contrast variants have separate precedence. | Admit the three enum cases and application selection/fallback order. Native token scope only; it does not silently retheme every platform subsystem. High-contrast variants/component styling deferred Stage 3. |
| [Brightness](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/engine/src/flutter/lib/ui/window.dart): `dark, light` | Describes palette brightness, not a request to alter OS settings. | Admit a platform-neutral `foundation` enum with those values. Do not import `dart:ui` into framework/layout. Unknown native input is not a third public enum case. |
| [ThemeData](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/theme_data.dart) | Large Material defaults/factory normalisation; `brightness` derives from colour scheme; values participate in equality/copy/interpolation/localisation. | Not admitted as a Material-compatible Stage 1 class. Recommend smaller **NativeThemeData**, detailed below. Explicit colour/font values have native mappings; Material defaults do not follow from those mappings. |
| [ColorScheme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/color_scheme.dart) | Semantic Material colour roles with defaults/fallback relationships; seed generation produces tonal schemes. `of(context)` delegates to Theme. | Role catalogue deferred Stage 3 palette/component policy: explicit Color values can map to native properties, but UIKit has no automatic counterpart for every Material role. Stage 1 reuses Color and named native tokens. Seed generation not admitted without an approved algorithm/dependency decision. |
| [TextTheme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/text_theme.dart) | Fifteen nullable TextStyle roles; merge/copy/apply; `of`/`primaryOf` delegate to Theme, defaults provided by Material Typography. | Fifteen-role/default catalogue deferred Stage 3 typography policy. Stage 1 exposes an existing TextStyle token and explicit native font metrics, without claiming Material or preferred-text-style geometry. |
| [IconTheme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/icon_theme.dart): `key, data, child`, `data`, `merge(key,data,child)`, `of`, `updateShouldNotify`, `wrap` | Inherited theme consumed by Icon/ImageIcon; merge fills missing fields; lookup resolves to concrete fallback values. | Deferred Stage 3 native icon/button-content subsystem. No admitted Icon consumer exists; an inert provider would be misleading. |
| [InheritedTheme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/inherited_theme.dart): `key, child`, `wrap(context,child)`, `capture(from,to)`, `captureAll(context,child,to)`; CapturedThemes.wrap | Captures nearest unique theme types for later wrapping; captured values do not automatically track their original source. | Ordinary attached-tree inheritance admitted via existing InheritedModel. Capture API deferred Stage 3 overlay/detached-content integration; no new theme capture/navigation mechanism in Stage 1. |
| [InheritedModel](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/inherited_model.dart): `key, child`, `createElement`, `updateShouldNotifyDependent`, `isSupportedAspect`, `inheritFrom(context,aspect)` | Whole-model or aspect dependency, supported-aspect search and notification after configuration change. | Reuse the existing experimental implementation and its tests. No public contract amendment is needed for theme aspect isolation. |

### Complete constructor/property inventory classifications

This inventory covers the entire inspected baseline constructors and relevant data properties, rather than treating missing Natively fields as unsupported evidence. Factory-only arguments are called out. Copy/equality helpers do not imply automatic native component consumption.

**ThemeData:** all constructor parameters / corresponding public data fields below are **not admitted as Flutter ThemeData in Stage 1**. These groups describe their possible later disposition, without approving any alias:

- Stage 3 native component policy can revisit `inputDecorationTheme, materialTapTargetSize, scrollbarTheme, visualDensity, colorScheme, brightness, canvasColor, cardColor, disabledColor, dividerColor, focusColor, hintColor, hoverColor, primaryColor, primaryColorDark, primaryColorLight, secondaryHeaderColor, shadowColor, unselectedWidgetColor, iconTheme, primaryIconTheme, primaryTextTheme, textTheme`, and `fontFamily`. Reuse native state lists/fonts/decoration where a particular component admits them.
- Stage 2 chrome/composition, then Stage 3 native styling, can revisit `scaffoldBackgroundColor, appBarTheme, bottomAppBarTheme, bottomNavigationBarTheme, bottomSheetTheme, floatingActionButtonTheme, navigationBarTheme, navigationDrawerTheme, navigationRailTheme`. No Stage 1 chrome consumer.
- Stage 3 component catalogue, each subject to its own capability gate: `actionIconTheme, badgeTheme, bannerTheme, buttonTheme, cardTheme, carouselViewTheme, checkboxTheme, chipTheme, dataTableTheme, datePickerTheme, dialogTheme, dividerTheme, drawerTheme, dropdownMenuTheme, elevatedButtonTheme, expansionTileTheme, filledButtonTheme, iconButtonTheme, listTileTheme, menuBarTheme, menuButtonTheme, menuTheme, outlinedButtonTheme, popupMenuTheme, progressIndicatorTheme, radioTheme, searchBarTheme, searchViewTheme, segmentedButtonTheme, sliderTheme, snackBarTheme, switchTheme, tabBarTheme, textButtonTheme, timePickerTheme, toggleButtonsTheme, tooltipTheme`. This is an audited inventory, not a promise to implement every component in Phase 15.
- No approved Stage 1 mapping: `adaptations` / stored `adaptationMap`, `applyElevationOverlayColor, cupertinoOverrideTheme, extensions, pageTransitionsTheme, platform, splashFactory, useMaterial3, useSystemColors, colorSchemeSeed, highlightColor, primarySwatch, splashColor, fontFamilyFallback, package, typography, textSelectionTheme`. Native platform identity cannot be switched by a Dart TargetPlatform value. Ink/elevation/selection emulation and Material/Cupertino conversions are not native theme foundation semantics. Font fallback/package loading needs a separate font-resolution contract.
- Deprecated `buttonBarTheme, dialogBackgroundColor, indicatorColor`: not admitted; no new legacy aliases.
- Constructors `raw` (the stored fields above), `from(colorScheme,textTheme,useMaterial3)`, `light/dark/fallback(useMaterial3)`, `copyWith` (the applicable fields above), `extension<T>`, `localize(baseTheme,localTextGeometry)`, `estimateBrightnessForColor(color)` and `lerp(a,b,t)`: not admitted as Flutter ThemeData helpers. Equality/hash are needed only for the proposed native value type. No animated theme or localisation engine is implied.

**ColorScheme:** the normal constructor requires `brightness, primary, onPrimary, secondary, onSecondary, error, onError, surface, onSurface`. Optional constructor parameters and corresponding properties are `primaryContainer, onPrimaryContainer, primaryFixed, primaryFixedDim, onPrimaryFixed, onPrimaryFixedVariant, secondaryContainer, onSecondaryContainer, secondaryFixed, secondaryFixedDim, onSecondaryFixed, onSecondaryFixedVariant, tertiary, onTertiary, tertiaryContainer, onTertiaryContainer, tertiaryFixed, tertiaryFixedDim, onTertiaryFixed, onTertiaryFixedVariant, errorContainer, onErrorContainer, surfaceDim, surfaceBright, surfaceContainerLowest, surfaceContainerLow, surfaceContainer, surfaceContainerHigh, surfaceContainerHighest, onSurfaceVariant, outline, outlineVariant, shadow, scrim, inverseSurface, onInverseSurface, inversePrimary, surfaceTint`. All are **deferred to Stage 3 explicit palette policy**, with application-supplied ARGB as the potential native mapping; no automatic role-to-UIKit mapping is claimed. Deprecated `background, onBackground, surfaceVariant` are **not admitted**. `light/dark/highContrastLight/highContrastDark` constructors, `copyWith`, `of`, equality/hash share that deferred role catalogue. `fromSeed` also has `seedColor, dynamicSchemeVariant, contrastLevel` and role overrides: **not admitted**, including its generation semantics. `fromSwatch(primarySwatch,accentColor,cardColor,backgroundColor,errorColor,brightness)` and colour `lerp` are **not admitted** in this slice.

**TextTheme:** all constructor properties and copy/merge roles are **deferred to Stage 3**: `displayLarge, displayMedium, displaySmall, headlineLarge, headlineMedium, headlineSmall, titleLarge, titleMedium, titleSmall, bodyLarge, bodyMedium, bodySmall, labelLarge, labelMedium, labelSmall`. `copyWith`, `merge`, `of`, `primaryOf`, equality/hash share that classification. `lerp` is deferred to a separately admitted theme-animation contract. `apply` arguments `fontFamily, fontSizeFactor, fontSizeDelta, displayColor, bodyColor` have an existing-value mapping but remain deferred with the catalogue; `fontFamilyFallback, package, letterSpacingFactor/Delta, wordSpacingFactor/Delta, heightFactor/Delta, decoration, decorationColor, decorationStyle` are **not admitted** until the existing TextStyle parity gaps close.

**IconThemeData:** `size, color, opacity, applyTextScaling` and `copyWith/merge/resolve/isConcrete/fallback/of` semantics are **deferred to Stage 3 native icon consumers**. `fill, weight, grade, opticalSize, shadows` are **not admitted** without a verified native symbol/font/rendering mapping; they cannot be forwarded as generic icon flags. `lerp` remains outside this non-animated slice.

**MediaQueryData / MediaQuery:** baseline constructor and corresponding properties:

| Fields / public contract | Stage 1 classification |
| --- | --- |
| `size, devicePixelRatio, padding, viewInsets, systemGestureInsets, viewPadding`; orientation getter; MediaQuery `key,data,child`, `of/maybeOf`, granular Of/maybeOf helpers, copy and inset-removal transforms | Existing admitted subset, unchanged geometry semantics. Preserve new observations through every transform. |
| `textScaleFactor` | Existing scalar contract retained, deprecated upstream. **Intentional linear deviation**; not equivalent to the baseline `textScaler`. |
| `platformBrightness, highContrast, disableAnimations` and their granular helpers | Proposed additions after environment approval, with capability availability retained internally. Boolean contrast/motion mappings below are intentional normalisations. |
| `textScaler` | Deferred to a separately approved native scaling/measurement slice; an Android 14 curve cannot be reconstructed from one scalar. |
| `boldText` | Deferred to Stage 3 native typography/accessibility policy: iOS Bold Text and Android API 31 `fontWeightAdjustment` have sources, but automatic weight application is absent and would alter measured metrics. Do not infer it from text scale. |
| `alwaysUse24HourFormat, accessibleNavigation, invertColors, onOffSwitchLabels, supportsAnnounce, navigationMode, gestureSettings, displayFeatures, supportsShowingSystemContextMenu, lineHeightScaleFactorOverride, letterSpacingOverride, wordSpacingOverride, paragraphSpacingOverride, displayCornerRadii` | Not admitted for this task: no theme-foundation necessity or approved end-to-end mapping. Existing viewport orientation remains sufficient; no hinge/chrome/input subsystem is added. |
| Platform-view construction/listening (`fromView`, MediaQuery.fromView), sizeOf/other helpers for unavailable fields | Native environment owner supplies snapshots instead of FlutterView/PlatformDispatcher. Flutter-specific construction not admitted; only helpers for admitted fields can be exposed. |

Existing `TextStyle` constructor/property omissions remain classified by the [complete Phase 12 audit](../API_FIDELITY.md#textstyle-constructorproperty-audit-used-by-phase-12). No Text/Text.rich constructor is changed by this proposal: their [complete baseline audit](../API_FIDELITY.md) continues to apply. `TextStyle.inherit` is deferred to a separately admitted default-text-style slice within Phase 15; explicit token lookup and existing merge are sufficient for this first foundation slice. [DefaultTextStyle](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/text.dart) has `key, style, textAlign, softWrap, overflow, maxLines, textWidthBasis, textHeightBehavior, child`: no partial provider with silently ignored paragraph fields will be exported. Full Flutter default-style behaviour is not claimed here.

Intentional deviations: native naming/data/defaults; explicit text-token consumption; no Material/Cupertino conversion, seed palette, icon/default-style/selection injection or animated interpolation; linear accessibility scaling; normalised contrast/motion observations; application theme overrides apply to admitted supplied tokens, not all UIKit/Android subsystem internals.

## 4. Native platform verification and fallback policy

Repository constraints: Counter directly compiles the iOS host with deployment target **iOS 15**; the independent Swift package declares **iOS 16 / macOS 13**. Do not assume macOS/CoreText Swift tests execute UIKit. Android app inherits **minSdk 24, compileSdk 36, targetSdk 36** from its configured Flutter Zero runtime's FlutterExtension; Material Components is **1.13.0**, Java/Kotlin target 17. These are inspected configuration values, not a new build result. Preserve both iOS build floors and all Android dependencies.

| Observation / native facility | Verified contract and version | Stage 1 mapping / fallback |
| --- | --- | --- |
| iOS system appearance | [UIKit dark-mode contract](https://developer.apple.com/documentation/uikit/supporting-dark-mode-in-your-interface), trait `userInterfaceStyle`; system dark-mode adoption iOS 13+. [Trait registration](https://developer.apple.com/documentation/uikit/adapting-your-app-when-traits-change) replaces deprecated traitCollectionDidChange on iOS 17+. | Sample the root trait environment without applying an application override to that source. Existing callback remains available on iOS 15/16; use availability-gated trait observation on newer versions when implementing. Unspecified traits mean unavailable brightness with the light compatibility fallback. Deduplicate observations; do not invent a global appearance notification. |
| iOS Dynamic Type | [UIFontMetrics](https://developer.apple.com/documentation/uikit/uifontmetrics) since iOS 11, `UIFont.preferredFont(forTextStyle:)`, content-size-category notification | Existing host samples default metrics for a **14-point reference** and exports a ratio. Keep this established scalar mapping; it is not all preferred text styles' scaling curves. Avoid applying UIKit scaling a second time to already scaled font sizes. |
| iOS contrast | [accessibilityContrast](https://developer.apple.com/documentation/uikit/uitraitcollection/accessibilitycontrast) iOS 13; [Increase Contrast notification](https://developer.apple.com/documentation/uikit/uiaccessibility/darkersystemcolorsstatusdidchangenotification) / isDarkerSystemColorsEnabled since iOS 8 | Available throughout current iOS floors. Export root trait high contrast; notification resamples same owner. No blanket rewriting of user colours. |
| iOS motion | [isReduceMotionEnabled](https://developer.apple.com/documentation/uikit/uiaccessibility/isreducemotionenabled), [status notification](https://developer.apple.com/documentation/uikit/uiaccessibility/reducemotionstatusdidchangenotification), iOS 8+ | Export as disableAnimations preference. No theme animation is added. Existing native transitions keep their own ownership/policies. |
| iOS dynamic colours | Semantic UIColor/asset colours adapt; [resolvedColor(with:)](https://developer.apple.com/documentation/uikit/uicolor/resolvedcolor(with:)) since iOS 13 explicitly resolves a value | Preserve UIKit-owned semantic defaults where no explicit token exists. ARGB transmission resolves to fixed colours and loses dynamic identity. Dynamic semantic colour handles/palette sampling are not admitted Stage 1 APIs; never substitute `.label` with a supposedly universal Dart colour. |
| Android light/dark | [Configuration.uiMode night mask and onConfigurationChanged](https://developer.android.com/develop/ui/views/theming/darktheme#configuration-changes); mask exists since API 8, standard system Dark theme from Android 10/API 29 | All supported APIs can report effective configuration; API 24–28 has no guaranteed system-wide dark toggle. Follow available configuration; undefined night mode means unavailable brightness with the light compatibility fallback. Existing Activity handles uiMode instead of being recreated. |
| Android font scaling | `Configuration.fontScale`; [Android 14 nonlinear scaling](https://developer.android.com/about/versions/14/features#non-linear-font-scaling) uses sp conversion via TypedValue.applyDimension/deriveDimension | Current resolver explicitly computes size × scalar × density, including API 34+. Preserve measurement/render consistency, but label linear deviation. Correct nonlinear support needs a separate native measurement contract; do not silently swap live TextView to sp while measuring the old scalar formula. |
| Android contrast | [UiModeManager.getContrast / addContrastChangeListener](https://developer.android.com/reference/android/app/UiModeManager#getContrast()) **API 34+**, contrast range −1…1 | Proposed highContrast = contrast > 0, with supported capability bit. API 24–33: unavailable, compatibility bool false, capability bit absent. No reflection/private secure-setting substitute. Native Material contrast processing remains native-owned; this bool does not encode its continuous response. |
| Android motion | [ValueAnimator.areAnimatorsEnabled](https://developer.android.com/reference/android/animation/ValueAnimator#areAnimatorsEnabled()) **API 26+**; [duration-scale listener](https://developer.android.com/reference/android/animation/ValueAnimator.DurationScaleChangeListener) **API 33+**; [Global animator duration scale](https://developer.android.com/reference/android/provider/Settings.Global#ANIMATOR_DURATION_SCALE) API 17+ | API 26+: disableAnimations = !areAnimatorsEnabled; observe duration scale and refresh on resume/power-save changes. API 24–25: read/observe the public global animator scale; zero means disabled. If that fallback cannot be read, mark unavailable and report false, not an invented Reduce Motion preference. This describes animator availability, not a complete iOS-equivalent accessibility setting. |
| Android resources / retained control appearance | Configuration-qualified resources, Resources.Theme attributes, ColorStateList and native text appearances; [Theme.rebase](https://developer.android.com/reference/android/content/res/Resources.Theme#rebase()) public API 29, `newTheme/applyStyle/resolveAttribute` API 1; [Material 1.13.0 requirements](https://github.com/material-components/material-components-android/blob/1.13.0/docs/getting-started.md) | Release LaunchTheme/NormalTheme resources use platform Light/Black NoTitleBar parents; FragmentActivity is launched with LaunchTheme, so NormalTheme metadata alone does not prove runtime application. Debug Material probe themes are not production evidence. For admitted text defaults, resolve current configuration's existing host theme and native text-view/text-appearance attributes, retaining ColorStateList. API 29+ can rebase resource styles; API 24–28 can reapply the known host style to a Resources theme. Neither operation updates retained View properties automatically. Explicitly refresh only unoverridden admitted properties; preserve identity. Full Material retheming and wallpaper palettes remain Stage 3. |

Bold Text/font-weight adjustment, Reduce Transparency, inversion and screen-reader interaction policies are not strictly required to choose this slice's colour/text tokens. They are not claimed as supported. Stage 3 must audit them before claiming native typography/effect/accessibility completeness. No Liquid Glass or Material Expressive implementation/dependency upgrade is justified by this preflight.

## 5. Environment decision and narrow ADR proposal

**An environment ABI amendment is required.** NATE v2 is exactly 176 bytes; every byte is assigned. Its codec rejects other lengths/versions. Neither a flags field nor a second environment transport exists. Text scaling is already carried; brightness, contrast, motion and availability cannot be expressed by the current snapshot/packet. SET_PROPERTY or navigation events must not be misused to carry system observations.

Missing capability → same native source/owner → synchronous initial query and existing environment event → snapshot conversion → MediaQuery aspect dependencies → existing BuildOwner/runtime flush. Theme selection reads system brightness only in system mode; explicit application selection removes that dependency. Contrast and motion remain separate preferences, including while application brightness is locked.

Proposed public media additions are `platformBrightness` (fallback light), `highContrast` and `disableAnimations` (fallback false), their nullable/non-nullable granular lookup helpers, and matching copy/equality/transform support. Unavailable is preserved internally and is not inferred from those public fallback values. No additional accessibility field is strictly necessary for this slice.

### Proposed amendment to ADR-0016: versioned root appearance observations

**Preflight status: proposed. Subsequently accepted by the owner on 2026-10-09; see Section 10 and the normative ADR-0016 amendment.**

- Context: exact NATE v2 cannot encode Stage 1 observations. Mutation v5 route `metrics` embeds **exactly one 176-byte NATE v2 record** and must remain byte-identical. This is a compatibility constraint, not a navigation architecture audit.
- Proposed decision: NATE **v3, 192 bytes**, for the existing application-root query/event. Retain offsets 8–175; header version becomes 3. Append `platformBrightness:u32` at 176 (0 dark, 1 light); `preferences:u32` at 180 (bit 0 high contrast, bit 1 disable animations); `available:u32` at 184 (bit 0 brightness, bit 1 contrast, bit 2 motion); reserved u32 at 188 must be zero. Unavailable values have canonical zero encodings; availability determines meaning. No flags for unrelated settings.
- Decode policy: exact lengths/versions, valid enum/bit combinations, reserved zero, all current geometry validation. Update the existing binding's query capacity and host writers together. Root v3 is required for the new system-following contract; an old root host must fail that capability requirement clearly. Preserve v2 decode/encode specifically for existing route metrics and legacy inspection; do not silently claim v2 has appearance preferences.
- Navigation compatibility: route metrics writers explicitly keep v2; no mutation version, opcode, payload or Navigator/Router change. The shared snapshot type has one representation with available observations; encoding is selected by its existing transport context, not a second environment owner.
- Media scope policy: root observations are application-wide system observations. A v2 route-local MediaQuery must not shadow them with default false/light values. Extend **existing MediaQuery's supported-aspect lookup**: a native v2 scope supplies geometry/scale, but not the new appearance aspects; those resolve from the ancestor declaring them. Root v3 declares all three aspects, including documented fallback values when a capability is unavailable. Aspect presence and native capability availability are distinct internal provenance. Whole `of/maybeOf` must compose missing aspects and register dependencies too. Explicitly constructed MediaQueryData is a complete local override, including its constructor defaults, consistent with Flutter. `copyWith`/inset-removal preserve provenance as well as values. NativeTheme at application level is placed above the existing Navigator, so selection does not read a stale route snapshot.
- Consequences: one query/event path, precise aspect propagation and unchanged presentation geometry. This requires approved changes to native_model, ffi, bootstrap/MediaQuery and both environment hosts, with v2/v3 fixtures. It does not require a new native view type, rendering path or navigation mechanism.
- Alternatives rejected: polling OS through a new channel; storing preferences in an unrelated property/event; squeezing flags into occupied v2 bytes; replacing embedded route records with v3 and implicitly altering mutation v5.
- Reversal/stop: if this root-global policy cannot preserve route-local geometry and explicit media overrides without Navigator changes, stop for owner decision. Do not broaden the amendment into navigation redesign or implement a second environment mechanism.

Approval was required before implementation and was received in Section 10. The original preflight changed no ABI. Capability availability remains internal transport/media provenance initially; a new public capabilities API is unnecessary.

## 6. Theme invalidation and ownership contract

Ownership analysis:
- Dart owns immutable theme configuration, application selection, token lookup/explicit overrides and structural layout.
- Natively owns dependency registration, resolved admitted values, metric request identities, property diffing, scheduling and transport validation.
- Native platform owns system observations, font shaping/measurement, semantic default colours, native control state feedback and active interactions.

Platform requirement being satisfied: update supplied appearance properties and measured font geometry when configuration changes, without losing native identity or replaying transient focus, selection, gestures or navigation state.

Why existing ownership needed extension: environment values/listeners were missing. Dependency-only native leaf rebuilds do not refresh metrics, so this approved slice uses StatelessWidget consumers and explicit compatible Text updates; that leaf path remains unchanged. No new invalidation algorithm is warranted.

| Change | Observable requirement | Existing mechanism |
| --- | --- | --- |
| Text/container colour or admitted native tint, same metrics | Affected property changes; no Create/Destroy, SetFrame, text measurement or layout invalidation caused by colour alone when composition remains compatible. Remove an override restores current native defaults. | Aspect consumer rebuild → compatible widget update → property diff/SET_PROPERTY. Keep TextMetricsIdentity/cache keys unchanged. Keep a BoxDecoration wrapper when its nullable colour changes; Container(color: null) can remove that wrapper and is a structural composition change. Button tint is not newly admitted. |
| Size/family/weight/style, existing text scale, explicit consumed padding/border dimensions | Affected intrinsic content remeasures or hits the correct metric cache entry, parents relayout under existing constraints; live controls use exactly the same effective font. | IntrinsicLeaf setters / updateLayoutNode, existing dirty-layout propagation, MeasurementRequest/cache, shared native resolvers. Spacing remains Dart geometry, not native Auto Layout/LinearLayout. |
| Unrelated token or unchanged effective value | No dependency notification to non-consumers, measurement or property mutation. | InheritedModel aspect equality. Broad `of` deliberately subscribes to all values; narrow lookups subscribe only to the token requested. Theme value changes do not globally flush measurement cache. |
| System brightness | System mode selects new configuration once; explicit mode keeps selected tokens and does not subscribe to brightness. Native defaults may still follow OS independently under the documented limited override policy. | Root environment → granular MediaQuery → NativeApp selection → inherited NativeTheme. No application restart. |
| Contrast / motion | Preference observers receive changes even in explicit light/dark mode. User colours remain user colours; no blanket contrast transform or added theme animation. | Separate MediaQuery aspects; native semantic defaults respond where the platform supports them. |

Implement the first slice with token lookup in ordinary builders and explicit `Text(style: resolvedStyle)` / Container properties. This already updates metric inputs on compatible widget update. If later ambient Text/default-style inheritance is approved, refresh the effective style identically on configuration updates **and dependency rebuilds** within the existing NativeControl/Text owners; tests must prove both paths before exposure. Do not reset unrelated native focus/selection/content state to restyle text.

Hot reload uses existing reassembly and retains compatible State/native IDs; new immutable values produce normal deltas. Hot restart uses existing session reset/cache/native-host reset and resamples environment before layout. There is no theme session, observer registry in Dart, or restart-specific theme scheduler.

## 7. Approved minimum public API

**NativeTheme / NativeThemeData** deliberately avoids promising Flutter Material defaults. The owner approved this exact subset on 2026-10-09; acceptance is tracked below.

- `NativeApp` and `NativeApp.router`: retain current required home/router and key, add nullable `NativeThemeData theme, darkTheme` and `ThemeMode themeMode = ThemeMode.system`.
- `NativeThemeData`: immutable constructor requiring `Brightness brightness`; nullable `Color backgroundColor, accentColor` and nullable existing `TextStyle textStyle`. Equality/hash; `copyWith` with those same four fields, null meaning retain in copyWith. Construct a replacement with omitted tokens to remove overrides. Text colour resides in TextStyle, avoiding two competing foreground owners.
- `NativeTheme(key, required data, required child)`: virtual inherited scope, no native wrapper. Scope replacement is explicit; partial component style uses existing TextStyle.merge or copies ambient data.
- `NativeTheme.of(context)` returns the resolved nearest data and subscribes to all fields. Proposed Natively-specific `brightnessOf`, `backgroundColorOf`, `accentColorOf`, `textStyleOf` subscribe only to their respective field (textStyle is one token in this slice). No public generic dependency/aspect graph.
- Selection: system dark chooses `darkTheme ?? theme`; light chooses `theme`; if neither supplies the selected configuration, synthesize only NativeThemeData with observed/explicit brightness and null tokens. Explicit light/dark selects the same way without reading system brightness. A supplied configuration's brightness describes its palette; selecting dark mode without darkTheme can fall back to a light palette, as upstream MaterialApp does. Reject inconsistent caller configuration only if an approved policy requires it, not through undocumented coercion.
- Defaults: null colour tokens preserve native-owned defaults; null textStyle preserves the existing 14-point/system-font metric contract, including current scalar text scaling. No automatic Container background, button tint, preferred UIKit role, Android text appearance, OS appearance override or selection colour is implied. Explicit token consumers provide the complete override for the properties they style. Resolving application mode does not write global UIKit traits or recreate/rebase Android activities.
- Shape/spacing: reuse BoxDecoration/BorderRadius/EdgeInsetsGeometry in component-local overrides. Defer global shape/spacing/button-state token names until Stage 3 consumers establish their necessity. An application can keep its own constants; there is no new ShapeTheme/SpacingTheme package.

**Approved usage — explicit StatelessWidget consumers:**

```dart
NativeApp(
  themeMode: ThemeMode.system,
  theme: const NativeThemeData(
    brightness: Brightness.light,
    backgroundColor: Color(0xfffafafa),
    textStyle: TextStyle(fontSize: 16, color: Color(0xff202020)),
  ),
  darkTheme: const NativeThemeData(
    brightness: Brightness.dark,
    backgroundColor: Color(0xff202020),
    textStyle: TextStyle(fontSize: 16, color: Color(0xfffafafa)),
  ),
  home: const Greeting(),
);

class Greeting extends StatelessWidget {
  const Greeting({super.key});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: NativeTheme.backgroundColorOf(context)),
    child: Text('Hello', style: NativeTheme.textStyleOf(context)),
  );
}
```

```dart
// A component override explicitly retains the other ambient tokens.
class Emphasis extends StatelessWidget {
  const Emphasis({super.key});

  @override
  Widget build(BuildContext context) {
    final ambient = NativeTheme.of(context);
    return NativeTheme(
      data: ambient.copyWith(
        textStyle: (ambient.textStyle ?? const TextStyle()).merge(
          const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      child: const EmphasisText(),
    );
  }
}

class EmphasisText extends StatelessWidget {
  const EmphasisText({super.key});

  @override
  Widget build(BuildContext context) =>
      Text('Emphasis', style: NativeTheme.textStyleOf(context));
}
```

The data tokens are native-capability class A/B property inputs; their lookup is virtual framework composition; system observations are class C platform environment. TextStyle/Container still use their existing native-capability limits. Accent is lookup-only until a caller supplies it to an already admitted colour property; Stage 1 does not turn it into adaptive-button configuration.

## 8. Finite acceptance matrix

These are the owner-approved implementation exit criteria; actual results appear below. Add focused cases to existing layers; expected geometry must use independent native observations or manually reasoned constraints, never the function under test. Reuse accepted [Phase 6 measurement evidence](../reports/phase_6_repair_acceptance.md) and Phase 10 invariants where unchanged; do not rerun their complete historical acceptance programmes.

| # | Requirement / finite assertion | Exact existing evidence layer to extend |
| --- | --- | --- |
| 1 | Nearest scope, local replacement, equal values, whole lookup and each of four token aspects; background-only changes do not notify text-style-only consumers. TextStyle is one aspect: its colour change rebuilds its consumer but does not dirty measurement. | Deterministic Dart [framework inherited tests](../../packages/natively_framework/test/inherited_test.dart) plus widgets mounted test harness, new theme cases. Source inheritance precedent is not native proof. |
| 2 | One initial system brightness sample and one live light→dark→light change select expected tokens, including within a route-local v2 media scope | Dart [bootstrap tests](../../packages/natively/test/bootstrap_test.dart), [MediaQuery tests](../../packages/natively_widgets/test/media_query_test.dart); actual UIKit RunnerTests and Android connected CounterAcceptanceTest for real host callbacks. |
| 3 | Explicit light/dark remains selected across OS change; local token overrides win; absent darkTheme fallback is specified; contrast/motion observers still update | Same Dart composition/media/theme harness. Native run verifies the limited supplied-token override; no OS-global override promise. |
| 4 | Colour-only text/container update with stable BoxDecoration composition emits property deltas, zero Create/Destroy/SetFrame and zero extra measurement calls; removal restores current native defaults | [text measurement regression](../../test/layout/text_measurement_regression_test.dart), [native controls tests](../../packages/natively_widgets/test/native_controls_test.dart); host property tests and actual mounted controls on each platform for restoration. |
| 5 | One size/family change and one text-scale change use the changed metric identity, produce correct constrained geometry, preserve colour-only cache reuse and render/measurement agreement | [intrinsic tests](../../packages/natively_layout/test/intrinsic_measurement_test.dart), [cache tests](../../packages/natively_layout/test/measurement_cache_test.dart), measurement regression, [FFI service tests](../../packages/natively/test/ffi_measurement_service_test.dart). UIKit UILabel/UIFont versus measured result; Android TextView/TextPaint versus measured result in connected tests. Existing native resolvers are not an independent oracle by themselves. |
| 6 | Same compatible key/type keeps native ID and exact UIView/View object through colour/metric/environment changes; mutable native interaction state is preserved | Dart native controls/diff tests; [Swift host tests](../../native/ios/Tests/NativelyIosTests/NativelyIosTests.swift), [Android host tests](../../examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt); identity assertions in the mounted native cases above. Do not substitute logical ID equality for native object identity. |
| 7 | Contrast and disabled-motion initial/change values, unsupported-capability policy, malformed/reserved-bit rejection; media inset transformations and route v2 scopes retain root observations | [environment wire tests](../../packages/natively_ffi/test/environment_wire_test.dart), MediaQuery/bootstrap tests; Swift host codec tests and Robolectric version-branch cases. One genuine iOS preference callback and Android API 34+ contrast/motion callbacks. Android API 24 fallback is a focused Robolectric/host branch check, not a full acceptance cross-product. |
| 8 | Reassembly retains state/native IDs and applies new tokens; restart discards old session/observers and samples fresh environment | [runtime session tests](../../packages/natively_runtime/test/runtime_session_test.dart), bootstrap fixture; one existing Counter runtime reload/restart path with identity instrumentation. Native language changes require rebuild, never Dart hot reload. |
| 9 | New affected native appearance/default-reset and font geometry behaviour independently evidenced on both platforms | [iOS RunnerTests](../../examples/counter/ios/RunnerTests/RunnerTests.swift) on UIKit simulator, [Android CounterAcceptanceTest](../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt) on emulator. Swift package macOS fallback and Robolectric count only as host/unit evidence. Physical-device work only if a specific platform discrepancy cannot be answered by these existing layers. |
| 10 | Approved API subset is audited completely, native mapping recorded, architecture/clean-room/format/analyser/changed regression gates pass; v5 bytes unchanged | Existing [CI quality gate](../../.github/workflows/ci.yaml), [platform gate](../../.github/workflows/platform-ci.yaml), architecture/hygiene tools, FFI v2/v3 fixtures and current v5 golden fixtures. Small pinned Flutter fixture for claimed ThemeMode/fallback/inheritance semantics using existing conformance/oracle tooling; no pixels or Material palette equivalence claim. |

Budget: one mounted themed Text/container tree, one UIKit simulator and one Android API 34+ emulator for new behaviour, plus focused host fallback branches. Combine colour/metric/identity checks in those runs; do not multiply every case by every OS setting/version. Stop when the finite assertions and applicable existing quality gates pass. A failing native contract requires a focused diagnosis, not a new broad probe programme. The owner approved this bounded verification budget on 2026-10-09.

## 9. Stage 1 implementation sequence and owner decisions

Approved minimum sequence (approval received 2026-10-09):

1. Accept the narrow environment ADR amendment and public subset/deviations. Record exact field/API admission in normative specs; keep the roadmap unchanged.
2. Add v3 environment golden/invalid-input cases and v2 route compatibility checks; extend the existing snapshot, codec, root query/event and native observers. Preserve v5 serialization and callback payload lifetimes.
3. Extend MediaQuery conversion/equality/aspects/transforms and partial native-scope inheritance; prove root observations remain visible under v2 local geometry without changing Router/Navigator. Stop on a conflict here.
4. Add native theme value/scope and NativeApp selection using existing InheritedModel and runtime scheduling; test explicit builder token consumption before exports. No default-style or adaptive-control expansion.
5. Resolve/reset only admitted Text/container properties through existing owners; validate colour versus metric invalidation, measurement parity and compatible identity. Ambient leaf metric refresh is outside this approval and remains unchanged.
6. Run the finite matrix and applicable existing quality gates; repeat API fidelity audit, document exact native evidence/fallbacks, then update SUPPORTED_SURFACE for the implemented experimental subset. Stop at Stage 1 acceptance; do not mark the whole Phase 15 complete.

Historical owner decisions, all explicitly approved 2026-10-09:

1. **Environment ADR/ABI approval:** approve the proposed root NATE v3 layout, existing-channel migration and partial MediaQuery scope policy while keeping route NATE v2/mutation v5 unchanged. This conflicts with ADR-0016's current exact root v2 contract until explicitly amended; implementation is blocked at this boundary.
2. **Public API approval:** approve NativeTheme/NativeThemeData and the four-token lookup/configuration subset, ThemeMode/Brightness, new media observations, and the limited supplied-token override/default policy. This includes using existing shape/spacing/component properties rather than freezing a new global catalogue. Flutter ThemeData/ColorScheme/TextTheme/IconTheme/default-style catalogues and adaptive Button remain later admitted slices. Approval must explicitly accept this bounded foundation as Stage 1's minimum scope; otherwise the unapproved token/default-style requirements remain open and Stage 1 cannot be declared complete.
3. **Scaling limitation approval:** accept the existing linear scaling contract for this Stage 1 slice, explicitly including the Android 14 nonlinear deviation and iOS reference-font limitation. If exact preferred/native nonlinear typography is mandatory now, pause this slice for a separate narrowly scoped measurement/scaling ADR; do not implement a Dart emulation or silently modify the measurement ABI.

No unresolved architectural/public API decision remains in this approved slice. No additional platform survey or speculative probe is necessary for these decisions. Source/documentation establishes the relevant boundary; new empirical work belongs to the listed implementation acceptance cases.

Historical preflight stopping criteria: await these approvals before production work; stop on required Navigator changes, mutation v5 changes, a second environment path, unapproved public/ownership expansion, failed metric/render parity or lost native identity. Stage 2 retains Scaffold/chrome/inset/keyboard composition. Stage 3 retains native adaptive controls, Material 3 Expressive and Liquid Glass. The preflight created only this record. The subsequent owner approval authorised Stage 1 implementation; Section 11 governs completion. Nothing was staged, committed or pushed.


## 10. Implementation approval — 2026-10-09

The project owner explicitly approved all three Section 9 decisions, including
exact root v3/route v2 separation, partial MediaQuery provenance, the minimum
public/default subset and visible linear-scaling limitations. The amendment is
now accepted in ADR-0016; ABI/native-host/API-fidelity contracts were updated
before production work. Sections above preserve the preflight proposal and are
read in conjunction with this approval. No Stage 2/3, navigation, dependency,
minimum SDK, staging, commit or push permission was granted. Acceptance remains
pending the finite matrix; approval is not passing test evidence.


## 11. Stage 1 implementation and acceptance — 2026-10-09

**Stage 1 is COMPLETE for the approved minimum subset.** The final selected
Android mounted case executed and passed after a non-destructive cold boot of
the same target. All ten criteria below combine their designated Dart and native
layers; no single method substitutes for the other layers. The public subset is
experimental. Phase 15 is not complete; Stage 2/3 remain unauthorised.

### Implemented contracts and ownership

- Existing root snapshot/query/event now uses the approved strict 192-byte NATE
  v3 with availability and canonical unavailable values. Route NATE v2 remains
  176 bytes; mutation v5 codecs, declarations and golden fixtures are unchanged.
- MediaQuery supplies three appearance observations and six granular helpers.
  Native route v2 data passes appearance lookup to the root; whole-model reads,
  copies and inset transformations preserve the approved provenance. Public data
  construction remains a complete local override.
- NativeThemeData, NativeTheme, ThemeMode, Brightness and both NativeApp
  constructors implement precisely Section 7. Nearest replacement, equality,
  four aspect dependencies, system selection, explicit selection and dark fallback
  are covered. Null copy arguments retain tokens; fresh data removes tokens.
- StatelessWidget consumers resolve tokens into existing TextStyle and
  BoxDecoration properties. Existing compatible updates, metric identities,
  caches and property diffing distinguish colour changes from metric changes.
  No new scheduler, dependency graph, leaf metric path or rendering owner exists.
- UIKit restores `.label` semantic text colour; Android resolves current theme
  attributes/ColorStateList using the existing AndroidX ThemeCompat rebase path.
  Font removal still follows the accepted measured 14-point/system-font contract.
  Native objects and interaction ownership remain with their existing hosts.
- Existing iOS trait/content-size hooks and Android configuration/resume hooks
  sample the same environment owner. Added preference observers are deduplicated,
  disposed at reset/root detachment, and reattached when fresh root sampling occurs.

Flutter API verified: repeated complete inventory in Section 3 and approved
constructor/member list in Section 7 against Flutter **3.47.2 / Dart 3.13.2**,
commit `d3b14c876900e553bc736ca19295fc09e3853e8e`. The independent
[generated fixture](../../tool/flutter_theme_oracle/fixtures/theme_selection.json)
records 12 ThemeMode/system/darkTheme selection cases and nearest replacement;
Natively's fixture-backed test passes all rows. This proves those shared semantics,
not Material ThemeData equivalence.

Intentional deviations: Natively-specific four-token data; no Material palette,
IconTheme/TextTheme/ColorScheme, default text inheritance, theme animation,
global native appearance override, automatic accent application or global
shape/spacing catalogue. Android font scaling stays linear even on API 34+;
iOS uses the existing reference-font scalar, not per-role preferred typography.
Android contrast is available only on API 34+; earlier versions return false with
availability absent. Motion describes Android animator availability, using the
approved public setting fallback on API 24–25. Unknown brightness returns the
light compatibility fallback without claiming native availability.

### Finite matrix results

| Criterion | Executed evidence | Result / remaining condition |
| --- | --- | --- |
| 1 inheritance/isolation | NativeTheme mounted Dart cases: complete replacement, whole/four aspect lookup, equal-value no notification; pinned nearest-theme fixture | PASS deterministic Dart |
| 2 system brightness | Bootstrap v3 events plus partial native MediaQuery cases; UIKit and Android real light→dark→light OS callbacks | PASS Dart/iOS/Android; fresh real light→dark→light Activity callbacks. Token selection and root-under-route-v2 inheritance are proved by Dart composition/media tests, not by the Android host fixture |
| 3 explicit selection/defaults | Five selection tests, including 12 independent Flutter fixture rows; local replacement/media overrides and null tokens | PASS deterministic Dart; no OS-global override claim |
| 4 property-only changes | Mounted Dart Text/container: property deltas, zero extra measurement/layout/SetFrame/create/delete; UIKit and Android exact retained views and current native-default reset | PASS Dart/iOS/Android; current light/dark ColorStateList including enabled/disabled colours, transparent background removal, exact objects and unchanged frame. Framework work counts are Dart evidence |
| 5 changed metrics | Existing intrinsic/cache/FFI regression cases plus mounted size/family/scale changes; independent UIFont/UILabel sizeThatFits comparison at scale 1/1.25; Android independent TextView/TextPaint comparisons | PASS Dart/iOS/Android; independent TextView/TextPaint size/typeface/width/height and NATM at 24-point serif, declared linear scale 1/1.25 |
| 6 compatible identity | Dart IDs; UIKit exact objects/tag/interaction flag; actual Counter UIView addresses and Counter State retained on real hot reload | PASS Dart/iOS/Android; exact TextView/container objects and tag/selected/activated state after colour, metric and environment changes |
| 7 preferences/fallbacks | Strict v3 fixture/invalid bits/reserved/unavailable/overflow cases; media transforms; UIKit genuine Increase Contrast and Dynamic Type callbacks, current Reduce Motion sampling; Android API 24 fallback host case | PASS wire/Dart/iOS/Android; genuine API 36 contrast and animator callbacks, initial preferences, reset/resample. API 24 fallback is host evidence. No live iOS Reduce Motion toggle claimed |
| 8 lifecycle | Bootstrap reassembly/restart, native observer dedup/dispose/resample checks; real existing Counter reload/restart | PASS existing Counter Dart/iOS reload/restart; Android reset/resample in mounted case plus observer disposal/dedup host tests. No separate Android hot reload run claimed or required by the single runtime-path budget |
| 9 independent platforms | One UIKit mounted case plus two affected UIKit wrapping regressions; Android selected mounted case | PASS independent UIKit and Android mounted assertions; failed launches retained as history |
| 10 audit/gates/compatibility | Pinned oracle, analyser, format, architecture/hygiene, focused Dart/native suites, route v2 and mutation v5 golden tests | PASS scoped local checks; whole CI jobs were not rerun or claimed |

### Exact executed checks

- Dart **3.13.5**: one affected 11-file regression run, **149 passed**:
  `bootstrap_test`, `native_theme_selection_test`, `native_theme_test`,
  `media_query_test`, `environment_wire_test`, `navigation_wire_test`,
  `publication_open_wire_test`, `text_measurement_regression_test`,
  `intrinsic_measurement_test`, `measurement_cache_test`,
  `ffi_measurement_service_test`. After adding the independent fixture/overflow
  cases, focused final runs passed **5 selection** and **16 wire** tests. These
  counts overlap the regression run; do not add them as disjoint test totals.
  The selection fixture also passes from the package test directory.
- Pinned Flutter **3.47.2 / Dart 3.13.2**: oracle generation succeeds (one
  Flutter test), and final Natively selection run passes **5 tests** on that Dart
  SDK. [Generator/procedure](../../tool/flutter_theme_oracle/README.md).
- Swift package: `swift test --filter
  'NativelyIosTests.test(RootEnvironment|EnvironmentSnapshot|NativelyIosGetEnvironment|NativeTextMeasurement)'`,
  **11 passed**. This is macOS host evidence, not UIKit proof.
- UIKit iPhone 17 Pro simulator, **iOS 26.0**: `xcodebuild` Runner selected
  `testThemeFoundationMountedUIKit`, **1 passed / 0 failures**. The two selected
  affected tests `testMeasurementMatchesUIKitWrapping` and
  `testFixedMaxLinesUsesUIKitViewportAndNativeScrolling`, **2 passed / 0 failures**.
  Independent exported xcresult summaries:
  [mounted](phase_15a_evidence/uikit_summary.json),
  [regressions](phase_15a_evidence/uikit_regression_summary.json).
- Real Flutter Zero Counter: hot reload returned code 0 and retained all three
  UIView addresses, Counter State and count 1 while white→blue token changed;
  hot restart returned code 0, new isolate/session, count 0 and fresh dark
  environment. [Recorded assertions](phase_15a_evidence/runtime_lifecycle.json).
  Native colours are independently covered by the UIKit case; runtime extension
  observes the token in Dart and queries view pointers via the existing C query.
- Android Robolectric: `:app:testDebugUnitTest --tests
  'com.natively.android.NativelyAndroidHostTest.theme*'`, **2 passed / 0 failures**:
  v3/route-v2 and observer lifecycle; API 24 unavailable-contrast/motion fallback.
  Final `:app:compileDebugAndroidTestKotlin` **BUILD SUCCESSFUL**.
- Android Pixel_9_Pro **API 36 arm64-v8a**, `emulator-5554`: final selected
  `themeFoundationMountedControlsAndSystemCallbacks`, **1 executed / 0 failed /
  0 ignored**, runner time **28.593 seconds**. See the [complete runner outputs](phase_15a_evidence/android_acceptance.txt)
  and [timestamped launch history](phase_15a_evidence/android_launch.txt).
  Exact selector/component:
  ```sh
  /Users/binemmanuel/Library/Android/sdk/platform-tools/adb -s emulator-5554 shell am instrument -w -r -e class 'com.natively.android.CounterAcceptanceTest#themeFoundationMountedControlsAndSystemCallbacks' com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
  ```
  The APK uses Counter `lib/main.dart`, built explicitly with
  `:app:assembleDebug :app:assembleDebugAndroidTest -Ptarget=lib/main.dart`.
  This method launches the Activity/runtime and mounts its native TextView/container
  fixture through the existing host. It observes production Activity brightness
  callbacks and real preference listeners. Dart app selection/invalidation counters
  are established by their separate deterministic tests. The earlier
  `theme_acceptance.dart` is iOS-specific runtime evidence, not this Android target.
- Android continuation diagnosis: original 15:25 startup root cause remains
  unknown. A normal launch waited 86,069 ms before returning timeout, then reached
  Activity/engine startup; a captured [main-thread stack](phase_15a_evidence/android_startup_stack.txt)
  waits in `IActivityManager.attachApplication` before app code, alongside system-wide
  service delays. Another selected attempt reported `failed to attach`. This
  implicates process attachment/services for the new delay, without proving the
  historical cause or an emulator defect. Native libraries loaded successfully.
  A second non-destructive cold boot of the same target allowed the final case
  to finish using unchanged installed APKs. No startup code, timeouts, SDK,
  dependency or AVD configuration changed; no unrelated process was terminated.
- Preserved intermediate outcomes: old 15:07 test APK executed one case and failed
  on restricted app-context `Settings.Secure` access during setup. Existing shell
  access fixes backup/restore; the corrected source was rebuilt/installed sequentially.
  One run passed the original assertions. A subsequently added null-drawable
  assertion failed because the decoration owner legitimately retains a drawable;
  it was corrected to independent rendered-background comparison with a fresh
  native View. Original assertions remain. Complete failure outputs are retained,
  followed by the final stronger pass; repeated runs are not disjoint test totals.
- Final Android assertions: initial light brightness/availability/preferences;
  fresh dark/light production callbacks; current native ColorStateList reset;
  property-only frame retention and rendered background removal; exact controls
  and tag/selected/activated state; independent TextView/TextPaint and NATM metric
  agreement at declared linear scales 1/1.25; genuine animator/contrast callbacks;
  host reset/registry clear/resample. Emulator settings restored and verified:
  `custom_bedtime`, motion/contrast keys absent, font scale 1.0. The final test-only
  build passes; no shared implementation changed during this continuation.
- Carried-forward implementation checks (unchanged Dart/shared inputs): strict
  analysis of repository, `tool` and `test` **no issues**.
  Architecture: **12 packages, 0 violations**; hygiene: **6 suites, 0 violations**;
  canonical format: **349 files, 0 changes**; `git diff --check` passes. Existing
  standalone navigation-oracle package-resolution warning during formatting does
  not change source or format results. No unrelated historical suite rerun.
  Current continuation checks: final Android test APK build **BUILD SUCCESSFUL**,
  `git diff --check` passes; **93 relative file links checked / 0 missing** across
  this record, API fidelity and supported surface. No shared production changes
  during continuation required another Dart/iOS regression run.

Focused discrepancy resolved: UIKit's actual UILabel fitting excluded font
leading while the existing unlimited-line NATM boundingRect included it
(24-point 58 versus 56; scaled 108 versus 105). Removed `.usesFontLeading` from
that existing measurement call, retaining `.usesLineFragmentOrigin`, the shared
font resolver and fixed-max-lines path. The independent mounted check and the
only two affected wrapping regressions now pass. No measurement ABI or algorithm
owner changed; this restores ADR-0012's metric/render agreement.

### Changed files and stopping condition

Normative approval records: [ADR-0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[FFI ABI](../FFI_ABI.md), [native hosts](../NATIVE_HOSTS.md),
[API fidelity](../API_FIDELITY.md), this record and its focused evidence files. The [exact file manifest](phase_15a_evidence/changed_files.txt) lists every changed/created path. `SUPPORTED_SURFACE.md` now records the implemented experimental subset and root
v3/route-v2 distinction; existing Phase 10 entries are identified as historical.

Production files: `natively` barrel/bootstrap/NativeApp; `natively_foundation`
barrel/new Brightness; `natively_widgets` barrel/new NativeTheme/MediaQuery and
existing native_environment conversion; native_model environment snapshot;
FFI root bindings/environment codec; iOS host/measurement host; Android
host/bridge/JNI root capacity and existing MainActivity resume hook.

Tests/fixtures: bootstrap, new selection/theme tests, MediaQuery/environment-wire
cases and root-v3 hex; existing Swift package/Runner tests and Android
host/CounterAcceptance tests; new pinned theme oracle generator/template/readme/
fixture; test-only Counter theme acceptance entrypoint. No new production package.

Acceptance stopping condition satisfied: all ten approved criteria have their
specified evidence; the single final Android case passes without failure/skip,
and unchanged earlier Dart/iOS evidence is retained. No required Stage 1 assertion
remains unverified. Historical failed runs remain in the evidence and are not
reported as passes. No physical-device, full CI, nonlinear-scaling, Material
catalogue or Android-specific Dart theme-demo claim is made.

Stop here. Future work stops on unapproved API/owner expansion, required
navigation/v5 changes, unresolved metric/render disagreement or lost native
identity. Stage 2/3, SDK/dependency changes and staging/commit/push remain outside
this work. No further architectural/API approval is needed for this completed
Stage 1 subset; subsequent stages require explicit owner authorisation.

## 12. Shared developer demo and integrated smoke follow-up

The [public Dart demo](../../examples/counter/lib/theme_demo.dart) now runs the
same entrypoint on iOS and Android. [Example launch instructions](../../examples/counter/README.md#shared-stage-1-theme-demo)
describe NativeApp mode state, explicit inherited token consumers, a compatible
keyed counter and a local amber scope. The existing instrumented
`theme_acceptance.dart` remains unchanged and separate.

One finite UI smoke sequence passed on each target, sequentially: iPhone 17 Pro /
iOS 26.0, then Pixel_9_Pro / Android API 36. Actual visible controls incremented
the counter and selected System/Light/Dark. Genuine OS light → dark → light
changes updated the rendered body colours; explicit selection resisted the
opposite system appearance while the system label updated. `Count: 1` survived
and the amber override stayed local. Original appearance preferences were restored.
See [targets, exact commands, six checkpoints per platform, screenshots and logs](phase_15a_evidence/theme_demo/README.md).

The focused iOS UI test passed **1 / 0 failures**; the Android UI sequence passed
all checkpoints. Demo analysis and formatting passed. No framework integration
defect surfaced, no public API or production owner changed, and no acceptance
programme was reopened. Counter retention and screenshots establish integrated
observable behaviour; exact native identity and measurement counts retain their
Section 11 evidence. The earlier statement excluding an Android Dart theme-demo
claim describes that historical acceptance run; this follow-up supplies that
separate app evidence. Stage 2/3 and staging/commit/push remain outside scope.

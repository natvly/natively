# Supported Surface

This file is the authoritative feature-status ledger.

Public API documentation and marketing must not claim more support than this file records.

## Status meanings

- `planned`: specified but not implemented
- `experimental`: implemented but not yet at compatibility/stability bar
- `supported`: required tests pass and behaviour is documented
- `unsupported`: intentionally unavailable

## Foundation gate

| Feature | Status | Requirement |
|---|---|---|
| Flutter Zero feasibility spike | passed with accepted limitations | Verified on iOS/Android (spikes/flutter_zero/RESULTS.md) |
| Licence selection | decision pending | Required before public release/contributions |

## Color values

| Feature | Status | Contract and verification |
|---|---|---|
| `Color`, `ColorSpace` | experimental | Complete admitted constructor/method/property surface, floating components, sRGB/extended sRGB/Display P3, conversion, luminance, interpolation and source-over. Numeric sRGB arithmetic is checked against pinned Flutter 3.47.2 source execution; extensions and native conversion limits are explicit in the [API audit](tasks/color_model_2026-12-11/API.md). |
| `Colors`, `ColorSwatch<T>`, `MaterialColor`, `MaterialAccentColor` | experimental | Full pinned palette and shade data, lookup, interpolation, equality/hash and diagnostic members. Material red/green/blue replace the previous pure-RGB constants. Every primary/shade entry is checked against an independent pinned-source fixture. |
| `Color.iosSystem`, `IOSSystemColor` | experimental | All 54 admitted UIKit colors remain native on iOS; Android uses the required authored fallback. Supported transformations remain adaptive. No guessed palette or private UIKit hierarchy. Self-referential view-tint transforms are diagnosed; native alpha-only tint transforms remain supported. |
| `Color.androidSystem`, `Color.androidPalette`, `Color.androidTheme` and Android color catalogs | experimental | Native OS roles, exact palette shades and native theme/overlay attributes with required iOS/availability fallback. Adaptive transformations retain sources; native state and paint owners remain authoritative. Android color capability2; UIKit-selected fallbacks continue on capability1. API24/34 native checks and actual API36/iOS27 light-dark-light public runs are recorded in the [Android color report](tasks/android_native_colors_2026-12-11/README.md). [Complete API and availability](../packages/natively/doc/android_colors.md). |
| `resolveColor(context, color)` | experimental | Explicit scheduled numeric snapshot of the nearest committed native ancestor, without crossing an uncommitted detached presentation. Removed contexts and unavailable owners fail clearly. Other-platform declarations select authored fallbacks; matching native declarations resolve against the registered destination. Capability1 admits UIKit sources and capability2 adds Android sources and its native snapshot function. [User guide](../packages/natively/doc/colors.md), [ownership](adr/0078-color-values-and-native-resolution.md), [verification](tasks/color_model_2026-12-11/README.md). |

## Core framework

| Feature | Status | Required before supported |
|---|---|---|
| Widget | experimental | In-memory lifecycle and compatibility tests passing (Phase 1) |
| StatelessWidget | experimental | In-memory lifecycle and element reuse tests passing (Phase 1) |
| StatefulWidget | experimental | In-memory lifecycle and state persistence tests passing (Phase 1) |
| State | experimental | In-memory lifecycle and setState tests passing (Phase 1) |
| BuildContext | experimental | In-memory lifecycle context subset (`widget`, `mounted`) (Phase 1) |
| Key | experimental | `Key`, `LocalKey`, `ValueKey<T>` identity tests passing (Phase 1) |
| inherited dependencies | experimental | `InheritedWidget`, `InheritedElement`, `InheritedModel`, `InheritedModelElement` with granular aspect tracking (Phase 10) |
| Listenable / ChangeNotifier / ValueNotifier | experimental | Existing foundation notification primitives; `ChangeNotifier` is available from the canonical `package:natively` barrel for application-owned Router policy inputs. The pinned API classification is in `docs/API_FIDELITY.md`. |


## Geometry

| Feature | Status | Requirement |
|---|---|---|
| Size | experimental | Value type equality, operations, and constraints handling (Phase 2) |
| Offset | experimental | Value type equality, vector operations, and positioning (Phase 2) |
| Rect | experimental | Value type geometric operations and derived rects (Phase 2) |
| EdgeInsets | experimental | Inset arithmetic, size/rect deflation, non-negative assertions (Phase 2) |
| Alignment | experimental | Fractional coordinates and alongOffset positioning (Phase 2) |
| Radius | experimental | Circular, elliptical, arithmetic, and lerp methods (Phase 9) |
| BorderRadius | experimental | 4-corner radii, symmetric, arithmetic, and lerp methods (Phase 9) |
| Matrix4 | experimental | 4x4 column-major affine/projective transformation matrix with wire serialization (Phase 9) |
| EdgeInsetsDirectional / EdgeInsetsGeometry | experimental | Directional inset arithmetic, start/end resolution against TextDirection (Phase 10) |
| AlignmentDirectional / AlignmentGeometry | experimental | Directional alignment fractional coordinates, start/end resolution against TextDirection (Phase 10) |

## Layout

| Feature | Status | Conformance |
|---|---|---|
| BoxConstraints | experimental | Invariant & property tests (`test/invariants/box_constraints_property_test.dart`) |
| SizedBox | experimental | Flutter fixtures (`sized_box_tight.json`, `sized_box_override.json`) |
| Padding | experimental | Flutter fixture (`padding_basic.json`), supports EdgeInsetsGeometry with ambient TextDirection (Phase 10) |
| Align | experimental | Flutter fixture (`align_center.json`), supports AlignmentGeometry with ambient TextDirection (Phase 10) |
| Center | experimental | Flutter fixture (`nested_acceptance_001.json`) |
| AspectRatio / FractionallySizedBox | experimental | Dart-owned structural sizing without native wrapper nodes. A ratio requires at least one bounded axis. A fraction requires a bounded axis for each non-null factor and uses ambient directional alignment. [Flutter geometry evidence and limits](tasks/remaining_public_apis_2026-12-02/README.md) |
| Wrap / WrapAlignment / WrapCrossAlignment | experimental | Dart-owned horizontal and vertical runs with directional alignment. Virtual by default. Optional native rectangular clip acts only during run overflow. No isolated save-layer clip. Touch routing follows existing native bounds. [Flutter oracle and two-host runtime evidence](tasks/remaining_public_apis_2026-12-02/README.md#native-wrap-verification) |
| LayoutBuilder / LayoutWidgetBuilder | experimental | Actual incoming box constraints, including unbounded axes, and one retained child. The callback executes in scoped layout and supports inherited dependencies and `updateShouldRebuild`. Flutter render-object extensions, speculative intrinsics and dry layout remain outside admission. |
| Row | experimental | Flutter fixtures (`flex_row_basic.json`, `flex_spacing.json`, `flex_main_axis_alignment_*.json`, `flex_cross_axis_alignment_*.json`, `flex_main_axis_size_min.json`) |
| Column | experimental | Flutter fixtures (`flex_column_basic.json`, `flex_multiple_flex_factors.json`, `flex_unbounded_error.json`) |
| Flexible | experimental | Flutter fixtures (`flex_loose_flexible.json`) |
| Expanded | experimental | Flutter fixtures (`flex_tight_expanded.json`, `flex_mixed_fixed_and_flex.json`, `flex_nested.json`) |
| Flex | experimental | Pure Dart FlexLayoutNode, MultiChildLayoutNode, ParentDataWidget<FlexParentData> (ADR-0013); finite main-axis overflow is recorded as `FlexOverflowDiagnostic` and reported in debug builds without changing layout semantics |
| Stack | experimental | Pure Dart StackLayoutNode, MultiChildLayoutNode, ParentDataWidget<StackParentData> (ADR-0014); Phase 8 Stack oracle fixtures pinned to Flutter 3.44.8 / Dart 3.12.2 |
| Positioned | experimental | Pure Dart virtual ParentDataWidget<StackParentData>; 0 LayoutNodes, 0 native wrapper views (ADR-0014) |
| PositionedDirectional | experimental | Pure Dart virtual ParentDataWidget<StackParentData>; resolves start/end against ambient Directionality into left/right, 0 LayoutNodes, 0 native wrapper views (Phase 10) |
| SafeArea | experimental | Pure Dart virtual composition over computed Padding, resolves MediaQueryData insets, 0 NativeNodes (Phase 10) |
| Container | experimental | Pure Dart composition over existing layout and decoration primitives (LimitedBox -> Align -> Padding -> decoration-derived clip -> DecoratedBox -> ConstrainedBox -> Padding margin -> Transform); 0 NativeNodes when unadorned; Phase 9 Container oracle fixtures |
| `Divider`, `VerticalDivider`, `DividerTheme`, `DividerThemeData` | experimental | Passive native paint with separate extent and thickness, density-aware zero thickness, directional horizontal indents, physical radius and `ThemeData.dividerTheme` defaults. [Guide and limits](DIVIDERS.md). |
| `AnimatedContainer`, `AnimatedPadding`, `AnimatedAlign`, `AnimatedPositioned`, `AnimatedPositionedDirectional` | experimental | Display-driven structural layout on iOS and Android. AnimatedContainer admits background decoration, alignment, padding, margin and box constraints including width and height. Older host binaries commit endpoints and completion without intermediate motion. [API and limits](IMPLICIT_LAYOUT_ANIMATIONS.md). |
| `AnimatedSize` | experimental | Animates its retained child's measured size and moves siblings in the same layout commit. Uses the existing native rectangular clip on overflow. Older host binaries commit the endpoint without intermediate motion. Verified on iOS 26.4 and Android API 24. [Audit and device evidence](tasks/remaining_public_apis_2026-12-02/animated-size-validation.md). |
| ScrollView / BoxScrollView | experimental | Flutter-like public type hierarchy shared by ListView and GridView. Public constructors expose native-backed axis, reverse, explicit controller, padding, pixel cache extent, `shrinkWrap`, and `ScrollViewKeyboardDismissBehavior.manual/onDrag/interactive`. A reversed main axis (`reverse`, or horizontal RTL) anchors content shorter than the viewport to the trailing edge, matching pinned Flutter 3.47.2 (2026-11-08). `shrinkWrap: true` sizes the main axis to the content clamped to the constraints (unbounded main axes measure every row), so `Align(alignment: Alignment.topCenter, child: ListView(reverse: true, shrinkWrap: true))` reads top to bottom; a shrink-wrapped view is never an automatic iOS route content scroll view and rejects `primary: true` (intentional deviation, see ADR-0017). Natively extension `keepsEndVisible` (ADR-0049, 2026-11-08): an at-end position stays at the end when the viewport or content extent changes (keyboard, appended messages), applied by the native iOS/Android host in its layout pass; touch, drag, fling, animations and explicit commands win; the view opens at its end unless the controller has a nonzero `initialScrollOffset`. Null dismissal behaviour resolves to manual because ambient ScrollBehavior is not admitted. When padding is null, BoxScrollView consumes ambient MediaQuery padding on the scroll main axis and preserves cross-axis padding for descendants; explicit padding overrides this behaviour (Phase 11/13) |
| SingleChildScrollView | experimental | Pure Dart SingleChildScrollLayoutNode (ADR-0017); exposes native-backed axis, reverse, padding, controller, child, and keyboard-dismiss options; vertical/horizontal axes, contentExtent, viewport clipping, dynamic event subscription, Directionality (LTR/RTL normalization with dynamic EdgeInsetsDirectional resolution) (Phase 11/13) |
| ListView / GridView | experimental | Public classes extend BoxScrollView while retaining Natively's LazyScrollView implementation internally; current lazy virtualisation supports finite child counts, pixel cache extents, fixed ListView item extents, existing child/grid delegates, and native manual/on-drag keyboard dismissal and the experimental interactive option (UIKit reversible dismissal; Android immediate-on-drag fallback) (ADR-0018, Phase 11B/13). Variable-extent rows are measured as soon as they are laid out, including rows above the viewport; the visible rows stay still through a relative, momentum-preserving offset correction (ADR-0018 leading-measurement amendment, Phase 15, verified in Dart and on iOS 27.0/26.4 and Pixel_9_Pro_Fold host tests). Since 2026-11-17: every ListView learns its unmeasured-row estimate from its first row until a later row is measured (ADR-0018 amendment); rows whose subtree holds no State are reused for entering rows (ADR-0052); on iOS a tracked jump of a viewport or more (scroll-indicator drags) is prepared in the same callback instead of being held (ADR-0043 amendment) |
| ScrollController | experimental | Programmatic jumpTo and native-backed animateTo with transactional rollback, duration and curve mapping (linear, ease, easeIn, easeOut, easeInOut), initialScrollOffset native sync, offset observation, attachment lifecycle, zero-mutation physical scrolling; keepScrollOffset deferred (Phase 11) |
| `PageView`, `PageView.builder`, `PageController` | experimental | Finite, full-viewport pages on a single route. Native paging and fractional progress, centered-page callbacks, accessible page actions and page-unit controller navigation. Builder requires a finite `itemCount`. Requires native scroll paging capability 1. [Contract and verification](tasks/page_view_2026-11-28.md). |
| Scrollbar | experimental | Native platform scroll indicator opt-in with optional explicit `ScrollController` validation. Styling, persistent-thumb, track, notification-filtering, interaction, and orientation controls are intentionally not exposed until native semantics exist (Phase 11) |

### Section (ADR-0069)

`Section` and `Section.builder` are experimental Natively extensions for
direct entries in `ListView(children: ...)`. A header, each row and a footer
use individual slots in the existing lazy list. Fixed `itemExtent` applies
to each slot. A builder needs a finite `itemCount` and supplies a widget for
each local index. Use a stable Section key to retain the group when groups
reorder and `findChildIndexCallback` when keyed builder rows reorder within
that group. Empty groups retain any header and footer.

A direct plain `Text` header uses the existing accessible paragraph with a
heading trait on capability 1. With older or unknown native host capabilities
it remains accessible as plain text. UIKit has a native header trait on the
supported iOS range. Android uses AndroidX heading metadata on API 24–27 and
the platform heading flag from API 28. A custom header or any footer uses its
own accessibility properties. Nested sections and sections emitted by
`ListView.builder`, `ListView.separated` or `ListView.custom` are not admitted.

### Native ListTile and Section (ADR-0069)

`ListTile` is experimental and is available standalone or in ordinary
direct and builder lists, including below wrappers. Title and subtitle
use plain Text. `ListTile.isStandaloneSupported(context)` checks the
ordinary-placement capability.

Grouped presentation uses direct rows in
`ListView(children: [Section(children: [ListTile(...)])])`. Use plain
Text for section labels and row titles/subtitles. Section labels remain
unstyled.
`ListTile.isSupported(context)` checks the active host before the
declaration is built.

iOS uses a bounded vertical inset-grouped UIKit table. Android uses
Material Components inside the existing lazy viewport. Both support
`ScrollController` and native scroll input. Keeping a grouped iOS
table preserves its attached `ScrollPosition`. An empty table clamps
the offset to zero. When ordinary children replace that table, the
controller attaches to the new owner and reapplies its initial offset.
On iOS ListTile capability 6, a forward vertical ListView containing direct
Sections of ListTiles can also contain ordinary children before, between
and after those sections. UIKit owns the table and its supplementary
views. Explicit ListView padding is additive to the native group insets.
Mounted keyed ordinary children keep their identity when moving between
supplementary positions. Ordinary section builders, custom section labels and
lists with alternate viewport options use the existing lazy list path.
Capability 3 through 5 binaries retain the original direct-only grouped contract.
Android accepts mixed declarations in its lazy Material list.
On iOS 26 and later with UIKit capability 9, an eligible grouped ListView
in a standalone floating NavigationBar body draws through the system
edges. UIKit adjusts the resting content for the safe area. Authored
vertical padding adds to that adjustment and to the measured remainder
of the footer clearance. This uses the existing standalone body path.
Earlier hosts and iOS versions retain their bounded grouped table.
[ADR-0069](adr/0069-native-list-tiles-and-sections.md#ordinary-standalone-grouped-viewport).

On iOS 26 and later with the independent grouped AppBar host capability,
an eligible direct grouped ListView can scroll behind its standard native
AppBar. UIKit keeps the content clear at rest. The active ordinary page
owns the association. Paired panes, sheets, Search, medium or large titles
and older hosts keep their existing geometry.
With the independent iOS grouped indicator capability, UIKit's native
vertical thumb also accounts for the extra standalone floating footer
clearance outside the system safe-area inset. Authored list padding
changes the content extent and leaves the separate track inset alone.
With the independent ordinary scroll indicator capability, a vertical lazy
list using the ordinary scroll host also applies its standalone footer
clearance to the native thumb when wrapped in `Scrollbar`.
On iOS capability 5, an eligible ordinary forward finite ListView uses
one plain UIKit collection with reusable stock cells. It works with
mixed rows and standard direct or lazy builders. Generic scroll ownership
continues for horizontal, reversed, shrink-wrapped, fixed-extent, custom
cache, end-following, managed primary/chrome and non-manual keyboard
dismissal options. Ordinary ListTile works in those lists on compatible
hosts. UIKit draws its native plain separators for ListTile rows.
Generic rows in the shared collection supply their own decoration.
ScrollController reports UIKit metrics and an explicit cold jump
prepares its destination before physical relocation. Existing finite count
requirements stay in effect. Android uses its existing generic lazy
viewport and native Material rows.

Starting with UIKit capability 7 and Material capability 5, ListTile accepts native
vertical padding and height minima and explicit glyph fields in a title
or subtitle's Text.style. UIKit also accepts its preferred headline role
and explicit subtitle spacing in IOSListTileStyle. IOSListViewStyle can
hide native UIKit separators. Omitted style and separator fields use the
native defaults. See the [styled row example](../examples/counter/lib/styled_list_tile_main.dart).

UIKit capability 8 and Material capability 7 support live leading and
trailing widgets in ordinary and grouped rows. Their measured sizes are
allocated by the native row. Each mounted child retains its own keys,
state, enablement and actions. A keyed reorder of a retained row keeps
those children. The existing lazy list lifecycle still applies when
offscreen children leave the retained range. A projected default
adaptive icon or unstyled accessible trailing IconButton uses the platform's
decoration or accessory. UIKit capability 11 and Material capability 8
give projected decorative icons the same `ColorScheme.onSurface` as
standalone `Icon.adaptive`. Without a scheme they keep native tint. Explicit
icon properties use the live child path. A styled component
`IconButtonTheme` uses the existing live trailing slot, where supported,
so its own button style and accessibility label are preserved. Earlier
hosts keep their original projected icon colors and accessory behavior
where live slots cannot be hosted.

Older compatible binaries retain passive composed leading in ordinary
rows, plus grouped passive leading with Material capability 6. Live
trailing and interactive leading require the newer host.

The app can set a canvas color for grouped lists through
`ThemeData.groupedListTheme` with
`GroupedListThemeData(backgroundColor: color)`. A local Theme that omits
this component inherits it. An explicitly empty GroupedListThemeData
clears the inherited component. In the absence of a component color,
the list uses the nearest explicit Scaffold background, then the theme
background or color scheme's surface. When these are absent the grouped
canvas follows the adaptive platform default. Android uses the existing
Material viewport paint. UIKit capability 10 supports this override and
earlier hosts retain their native grouped background. Cards, headers,
separators and press states keep their native appearance.

See the [complete contract](adr/0069-native-list-tiles-and-sections.md)
and [ordinary ListTile example](../examples/counter/lib/ordinary_list_tile_main.dart).

### Listener builders

`ListenableBuilder`, `ValueListenableBuilder<T>`, `TransitionBuilder` and
`ValueWidgetBuilder<T>` are experimental. The two builders use the existing
Dart State and Listenable lifecycle and can reuse a supplied child. All three
builders are available on the same basis on iOS and Android.
[Pinned API and conformance](tasks/notez_builders_2026-11-27.md).

### Managed iOS primary scroll (2026-10-13)

`ScrollView`, `BoxScrollView`, every admitted `ListView`/`GridView` constructor,
and `SingleChildScrollView` admit experimental `bool? primary = null`.
Effective primary is `primary ?? (controller == null && scrollDirection == Axis.vertical)`;
`primary: true` with a controller fails with `ArgumentError`. This designates
native route content; PrimaryScrollController, inherited controller lookup and
automatic controller attachment remain not admitted.

For each managed iOS AppBar route (a direct AppBar or one extracted behind a
wrapper widget, 2026-10-21), the first eligible scroll in tree order uses
UIKit automatic insets and the route's content-scroll association. Scrolls nested
inside another scroll viewport are excluded. `primary: false` opts out. Scaffold offers
the viewport space under the bar even with `extendBodyBehindAppBar: false`
(intentional platform-determined deviation). Scaffold allocates no top slot.
The selected scroll consumes top/bottom media padding without duplicating it
in Dart. Explicit content padding remains supported.

On iOS 27.0.x and 27.2.1, a pushed page with an expanded managed AppBar and a
barless predecessor places its default primary viewport below the measured bar.
UIKit still collapses and expands the title and owns interactive Back.
Explicit `extendBodyBehindAppBar: true` preserves the full viewport and the
under-bar scroll effect. Other runtimes and unnegotiated hosts retain the
ordinary full viewport. [ADR-0042](adr/0042-native-appbar-large-titles.md).

An outer `SafeArea` still insets the viewport. For a full-width scroll-edge
effect on iOS 26 and later, apply horizontal `SafeArea` inside the scroll
content. This keeps the rows clear of system intrusions while UIKit's effect
spans the viewport.
[Landscape comparison](tasks/freshline_ios_landscape_appbar_2026-11-28.md).

On iOS 26 and later, a direct paired branch page without an AppBar applies the
same UIKit inset ownership to its first eligible vertical scroll. An ordinary managed AppBar
Scaffold body without an automatic content scroll starts below the native bar
by default. The measured body consumes the top inset once. Explicit extension
starts the body at the local top and retains the inset in MediaQuery. See
[ordinary iOS AppBar body placement](adr/0023-native-navigation-and-routing.md#accepted-amendment-resting-body-below-an-ordinary-ios-appbar).
In the direct-Scaffold
Android medium/large collapsing envelope, the primary native scroll participates in AppBarLayout nested
scrolling and native lift-on-scroll. Standard/static AppBars do not gain that
association; their linked scroll-under behavior remains deferred. This is not a
Dart scroll-notification or `notificationPredicate` compatibility claim.

The [complete pinned audit](API_FIDELITY.md#primary-scroll-correction--2026-10-13)
and [runtime record](tasks/stage_2_native_app_bar_api_preimplementation.md)
distinguish geometry verification from owner visual/swipe acceptance.

## Decoration and painting

| Feature | Status | Requirement |
|---|---|---|
| BoxDecoration | experimental | Color, border, borderRadius, shape, normal boxShadow, clamp gradients, image, documented blend subset; iOS/Android rendering parity tests (Phase 9) |
| DecoratedBox | experimental | Transparent ProxyLayoutNode; maps visual properties to ABI v1 wire format (Phase 9) |
| BorderSide / Border | experimental | Solid borders with color and width; dimensions EdgeInsets; uniform and asymmetric (Phase 9) |
| Radius / BorderRadius | experimental | Uniform and asymmetric corner radii (Phase 9) |
| BoxShape | experimental | BoxShape.rectangle, BoxShape.circle (Phase 9) |
| gradients / shadows / decoration images | experimental | Clamp LinearGradient/RadialGradient/full-turn SweepGradient; normal BoxShadow; DecorationImage with Network/Asset/File/Memory ImageProviders (Phase 9) |
| Transform | experimental | Transform.rotate, Transform.translate, Transform.scale with finite 2D matrix storage and proxy layout (Phase 9) |
| Clipping | experimental | ClipRect, ClipRRect, ClipOval, Container decoration clipping, Stack.clipBehavior; arbitrary ClipPath deferred (Phase 9) |
| `GlassContainer` / `GlassGroup` | experimental | Compatible hosts use Liquid Glass on iOS and iPadOS 26+, native UIKit backdrop materials on earlier iOS and iPadOS, and a translucent Material tone on Android API 24+. Shaping and tint affect the surface. Padding and child interaction apply on every host. `GlassContainer.symbol` centers an Icon in a requested square on all hosts and defaults to foreground blur during a supported group morph. Held feedback and merging are Liquid Glass features. The other backings paint independently and older host binaries retain transparent child presentation. [Contract](adr/0065-native-glass-surfaces.md) |
| `GlassTransition.morph` / `GlassForegroundTransition.blurAndFocus` | experimental | On capable iOS and iPadOS 26+ hosts, surface insertion and removal animate with UIKit glass. Passive Text, loaded Image and Icon foregrounds can opt into blur and refocus. Live controls remain sharp. Android, earlier iOS and iPadOS, older host binaries, and Reduce Motion apply the final layout immediately. [Contract](adr/0065-native-glass-surfaces.md#foreground-morph-amendment--11-december-2026) |

## Environment and display

| Feature | Status | Requirement |
|---|---|---|
| live root viewport metrics | experimental | Phase 15A; existing synchronous root query/events use exact-size 192-byte NATE v3; route metrics retain exact-size 176-byte NATE v2; mutation v5 unchanged |
| SafeArea / system insets | experimental | Phase 10; Dart-owned subtree response to iOS safeAreaInsets / Android WindowInsets (padding, viewPadding, viewInsets); Android system gesture insets exposed separately |
| edge-to-edge root window | experimental | Phase 10; full drawable root viewport on iOS/Android |
| text scale | experimental | Native scalar scale propagates through MediaQuery and text measurement/cache/live font geometry. Approved limitation: Android linear scaling, including API 34+; iOS reference-font scalar, not per-role preferred typography |
| inherited directionality | experimental | Phase 10; ambient TextDirection propagation via Directionality, granular invalidation |
| device / viewport orientation | experimental | Phase 10; portrait/landscape state derived from viewport plus rotation/resize propagation |
| preferred/supported orientation policy | planned | Phase 10; public orientation-lock API only after lifecycle/policy contract is specified |


## Native controls

| Feature | Status | iOS | Android |
|---|---|---|---|
| Text / Text.rich | experimental | Retained passive NativeParagraph allocation/UILabel paint child (ADR-0050), native configured measurement with the same label configuration and NSAttributedString; inherited defaults, per-font scaling, wrapping, all four overflow modes and maxLines ([current full audit](tasks/native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md)) | Passive TextView/StaticLayout and SpannableStringBuilder; same resolved public paragraph subset and retained identity; native glyph metrics intentionally differ from Flutter |
| InlineSpan / TextSpan | experimental | Platform-neutral span hierarchy with recursive flattening, style inheritance, run coalescing, and UTF-16 range indexing | Platform-neutral span hierarchy with recursive flattening, style inheritance, run coalescing, and UTF-16 range indexing |
| WidgetSpan | unsupported | Not admitted; no approved UIKit-native mapping has been established for arbitrary inline Natively widgets without cross-layer layout/subview lifecycle ownership | Not admitted; no approved Android-native mapping has been established for arbitrary inline Natively widgets without cross-layer layout/subview lifecycle ownership |
| Button | experimental | UIButton; Natively-specific required String `label` / required nullable `onPressed`; null disables, retained native identity and accessibility; finite tight constraints ([acceptance](tasks/stage_2_button_label_disabled_preimplementation.md)) | Framework Button; same label/callback contract, native enabled state/listener removal and retained identity; finite tight constraints |
| TextButton | experimental | Default system UIButton with shared native value setters; plain single-line Text terminal through admitted component wrappers, H1–H3 styling/interactions and native focus; native preferred fit plus Dart outer constraints, one accessible retained control ([current completion](tasks/stage_2_text_button_implementation.md#current-continuation-coordinated-production-ready-textbutton), [complete API inventory](API_FIDELITY.md#approved-expansion-verification-boundary)) | Locally themed installed MDC MaterialButton text style; same approved public subset and identity; native MeasureSpec fit plus Dart constraints; native appearance/feedback |
| FilledButton, FilledButton.tonal, OutlinedButton, ElevatedButton and icon constructors | experimental | Ordinary native controls with one projected title and optional image. Uses stock UIKit filled, tinted, and bordered configurations (bordered for both outlined and elevated). Component themes and the ordinary IOSButtonStyle override apply. | Pinned MDC Expressive profiles with native touch targets, shape, ripple and state-managed elevation. Component themes and semantic color roles apply. All variants need a current host. [API inventory](API_FIDELITY.md#experimental-filled-outlined-and-elevated-label-buttons) |
| SelectableText / SelectableText.rich | experimental | UITextView (`isEditable = false`, `isSelectable = true`, `isScrollEnabled = false`, zero insets); native selection handles, loupe, contextual action menu, and accessibility; preserved across compatible rebuilds; mixed styles via `NSAttributedString` (ADR-0020, Phase 12) | TextView (`setTextIsSelectable(true)`, zero padding, disabled font padding); native selection handles, floating action mode, copy/select all, and accessibility; preserved across compatible rebuilds; mixed styles via `Spannable` (ADR-0020, Phase 12) |
| SelectionArea / SelectableRegion | unsupported | Not admitted; UIKit does not provide Flutter-style cross-view selection across independent native controls without framework-owned selection coordination/overlays (ADR-0020, Phase 12) | Not admitted; Android does not provide Flutter-style cross-view selection across independent native controls without framework-owned selection coordination/overlays (ADR-0020, Phase 12) |
| Clipboard | experimental | UIPasteboard via C ABI `natively_ios_clipboard_*`; programmatic setData/getData/hasStrings (ADR-0020, Phase 12) | ClipboardManager via C ABI `natively_android_clipboard_*`; programmatic setData/getData/hasStrings (ADR-0020, Phase 12) |
| TextField | experimental | One retained directly decorated UITextField (single-line) / UITextView (fixed or unbounded multiline with native overflow scrolling); native focus, selection, composition, secure entry and IME traits; surrounding Natively scrollables reveal focused editors above `viewInsets` (ADR-0021) | One retained directly decorated EditText configured single-line or fixed/unbounded multiline with native overflow scrolling; native focus, selection/composing spans, secure entry and IME flags; surrounding Natively scrollables reveal focused editors above `viewInsets` (ADR-0021) |
| Switch | planned | UISwitch | native switch |
| Slider | experimental | Continuous UIKit UISlider, with stock track interaction and adjustable accessibility | Continuous MDC Slider, including native track taps and cancellation. Both hosts require a bounded width and capability 1. [Scope and verification](tasks/remaining_public_apis_2026-12-02/slider-validation.md). |
| SegmentedButton / ButtonSegment | experimental | UIKit single-selection segmented control with native selection and accessibility. Plain `Text` segment titles, horizontal layout and one selected value. | Stock MDC single-selection group. Both hosts require capability 1 and room for native preferred dimensions. [Scope and verification](tasks/remaining_public_apis_2026-12-02/segmented-button-validation.md). |
| RefreshIndicator / RefreshController | experimental | UIKit refresh control attached to the retained ordinary vertical scroll. The callback settles the native presentation. | Stock AndroidX direct interception on an ordinary non-nested vertical scroll. Capability 1 and an explicit compatible scroll are required on both hosts. The controller works with an app-provided accessible action. [Scope, packaging and verification](tasks/remaining_public_apis_2026-12-02/refresh-indicator-validation.md). |
| showTimePicker / TimeOfDay / DayPeriod | experimental | Stock UIKit time wheels and native Done/Cancel in the existing iOS sheet. Done samples the committed wheel value, including the previous value if a wheel is still moving. | Stock MDC time dialog with native dial and keyboard modes. Both platforms require picker capability 1. Older host binaries are detectable before presentation. [Scope and actual runtimes](tasks/remaining_public_apis_2026-12-02/time-picker-validation.md). |
| showDatePicker | experimental | iOS 16+ stock UIKit calendar in the existing sheet. iOS 15 builds, with the date-picker capability unavailable. | Stock MDC date dialog. Both hosts support inclusive Gregorian day bounds and an optional initial date. Done requires a selection, and confirmation returns a local `DateTime`. [Scope and actual runtimes](tasks/remaining_public_apis_2026-12-02/date-picker-validation.md). |
| showDialog | experimental | The direct `AlertDialog` root uses the stock alert. Widget content and AlertDialog.custom use a centered UIKit custom presentation with floating dialog capability 1. Older sheet-only hosts report unavailable. | The direct `AlertDialog` root uses the stock Material alert. `MaterialAlertDialogBuilder.setView` hosts arbitrary retained content in the native custom panel. Both routes keep explicit typed pop. Host 5 admits Android application bindings for a native title, keys and buttons around the widget body. [Current verification](tasks/remaining_public_apis_2026-12-02/dialog-extensions-validation.md). |
| AlertDialog | experimental | `UIAlertController(.alert)` owns stock presentation, action styles and dismissal. Capability 3 applies the Dart color scheme's brightness. Version 4 adds native fields, submit and live text, enabled and preferred updates. | `MaterialAlertDialogBuilder` owns the Material surface and up to three button slots. Capability 3 applies the caller's Dart color roles while retaining explicit native component colors. Version 4 adds native fields, submit, choices, XML resources, dismissal options and live text and enabled updates. Android version 5 accepts native adapter, cursor and listener bindings through `NativelyDialogProvider` and `NativelyDialogBinding`. Both support widget composition via `AlertDialog.custom`. On either platform, capability 1 requires an action, and capability 2 or later permits an empty list. [Developer guide](../packages/natively/doc/native_dialogs.md) · [Verification](tasks/remaining_public_apis_2026-12-02/alert-dialog-validation.md). |
| LinearProgressIndicator | experimental | UIKit progress bar for a number. **Null uses a centered native activity spinner and a taller fitted allocation.** | MDC linear bar for both known and unknown progress. Both hosts require a bounded width and capability 1. [Scope and verification](tasks/remaining_public_apis_2026-12-02/linear-progress-validation.md). |
| Image | experimental | Native source proxy + UIImageView | Native source proxy + ImageView |
| SingleChildScrollView / ScrollView | experimental | UIScrollView; native touch handling, momentum, active-axis bounce for long and short content, viewport clipping, zero-mutation active scrolling (Phase 11) | NativelyScrollView; OverScroller touch/fling momentum, multi-pointer tracking, viewport clipping, zero-mutation active scrolling (Phase 11); platform EdgeEffect edge overscroll (stretch on Android 12+) and Android touch-slop drag start (Phase 15, verified on the Fold) |


## Runtime and tooling

| Feature | Status | Notes |
|---|---|---|
| Flutter Zero runtime adapter | experimental | RuntimeAdapter / RuntimeSession; concrete pinned adapter in the natively composition root |
| canonical application bootstrap | experimental | Canonical `runApp(Widget app)` in `package:natively/natively.dart`. Synchronous host admission, managed initial and repeated app configuration, and native attachment after successful initial projection (ADR-0008) |
| framework error observer | experimental | `setFrameworkErrorObserver` and `FrameworkErrorDetails` in `package:natively/natively.dart` on iOS and Android. Managed failures go to the default diagnostic and registered isolate-local observer. See [migration from Dart Zone handling](RUNTIME_LIFECYCLE.md#framework-error-reporting) (ADR-0008). |
| managed runtime toolchain | experimental | Pinned Flutter Zero and engine content identity; verified generations with atomic link activation, identity/completeness checks, and documented legacy migration limits (ADRs 0009/0011) |
| Natively CLI | experimental | Structured CLI suite: `create`, `run`, `build`, `doctor`, `devices`, `clean`, `test`, `runtime`, `version`, `format`, `analyze`, `pub` (`docs/CLI.md`) |
| hot reload / reassemble | experimental | Schedules rebuild using retained tree; runtime unit tests; interactive tool validation remains separate |
| hot restart / reset | experimental | Cancels pending flush, unregisters callback before callable close, disposes tree, resets engine/host |
| VM service/debug integration | experimental | VS Code F5 uses the Natively device picker and `natively run` with the managed debug adapter. Startup and later Dart breakpoints, hot reload on save, and stop/relaunch were verified on iOS 26.4 Simulator and Android API 36 emulator. Older Android scaffolds need the [launch flag migration](CLI.md#android-launch-breakpoints). |


## Native logical model

| Feature | Status | Requirement |
|---|---|---|
| NativeNodeId | experimental | Deterministic identity and allocator (`natively_native_model`) |
| NativeNode / NativeTreeSnapshot | experimental | Platform-neutral logical descriptors and snapshots (`natively_native_model`) |
| NativeProperty / NativeValue | experimental | Typed platform-neutral property model (`natively_native_model`) |
| NativeEventDescriptor | experimental | Platform-neutral event identity and descriptor (`natively_native_model`) |
| NativeMutation / MutationBatch | experimental | Canonical mutation model and batching (`natively_native_model`, ADR-0003) |
| ScrollToMutation | experimental | Opcode 0x0A SCROLL_TO; Little-Endian wire encoding with strict geometry validation (Phase 11) |


## Engine

| Feature | Status |
|---|---|
| Element reconciliation | experimental (in-memory in `natively_framework`; engine flush coordination in `natively_engine`) |
| dirty rebuild scheduling | experimental (`ProductionDirtyQueue` in `natively_engine` implementing `ElementScheduler`) |
| layout invalidation | experimental (in-memory in `natively_layout` `LayoutOwner`; engine flush coordination in `natively_engine`) |
| native-state diff | experimental (`NativeDiffer` in `natively_engine`) |
| mutation batching | experimental (`MutationBatch` in `natively_native_model` and diff production in `natively_engine`) |
| development transport | planned |
| FFI transport | experimental | Binary ABI v1 encoder/decoder, C ABI bindings, single-call binary buffer handoff (`packages/natively_ffi`) |
| iOS native host | experimental | `NativelyIosHost` with UIView registry, two-phase commit, UIKit main-thread mutator, logical onPressed UIButton target/action and legacy onTap route |
| Android native host | experimental | `NativelyAndroidHost` with View registry, two-phase commit, UI thread mutator, logical onPressed Button listener and legacy onTap route, `NativelyViewGroup` Dart-owned layout (`native/android`) |

## Policy

Never mark a feature `supported` in the same commit that merely introduces its first implementation unless all required tests and documentation are already present.

A stub is not experimental. It is unsupported.


## Specialised subsystems

| Feature | Status | Specification |
|---|---|---|
| Text input/focus/IME | planned | `docs/TEXT_INPUT.md` |
| Animation subsystem | planned | `docs/ANIMATIONS.md` |
| Graphics surface | unsupported | Requires future ADR |

## Phase 4 scope and admission record

Text and Button are capability class A (native controls), owned by `natively_widgets` with UIKit application owned by `native/ios`. No native measurement or structural UIKit layout is used. Their experimental constructors intentionally omit unsupported parameters; unsupported intrinsic/loose sizing throws. Button is Natively-specific. No Flutter Text typography, sizing, or full source-compatibility claim is made. The pinned compatibility baseline remains Flutter 3.47.2 / Dart 3.13.2.

`NativeControlRoot` / `NativeControlRootElement` are experimental bootstrap adapters, not a general public container catalogue. Only actual native controls receive native IDs. Existing SizedBox, Padding, Align and Center remain virtual. The internal native-control abstraction is not exported as a widget extension API. The explicit two-slot `Phase4VerticalFixture` and real Counter are available only through `package:natively_widgets/testing.dart`, never the normal catalogue.

Tests: widget native-control regressions; `test/native_integration/ios_counter_vertical_slice_test.dart`; runtime lifecycle tests; Swift host tests; Flutter Zero `RunnerTests.testCounterUIKitRoundTripRetainsObjects` on iPhone 17 simulator. Android, text measurement, rich text, general styling, Flex/Column/Row, Stack and scrolling remain outside this phase. No feature is promoted to `supported`.

## Phase 5 scope and admission record

Phase 5 extends the canonical Counter vertical slice to Android, mapping the exact same logical Counter fixture (`Text` and `Button`) to Android `TextView` and `Button` hosted in `NativelyViewGroup`. No Android structural layout systems (`LinearLayout`, `ConstraintLayout`, Compose) are used; all positions and sizes originate from Dart layout and are converted to device pixels via `NativelyDensity`. Two-phase commit guarantees atomicity before mutations touch live Views.

Native object identity is preserved across compatible property updates (`assertSame(initialTextView, updatedTextView)`). JNI threading enforces execution on the Android UI thread (`Looper.getMainLooper()`). Startup readiness guards against mutation delivery before `rootView` attachment (`HOST_NOT_READY` = -19).

Tests: `test/native_integration/android_counter_vertical_slice_test.dart`; Robolectric unit tests (`NativelyDensityTest`, `NativelyWireDecoderTest`, `NativelyAndroidHostTest` - 23 passing tests); CMake compilation of `libnatively_android.so` across `arm64-v8a`, `armeabi-v7a`, `x86_64` and APK packaging via `./gradlew assembleDebug`. Native text measurement (Phase 6) and public Flex/Row/Column (Phase 7) remain outside this phase. No feature is promoted to `supported`.

## Pre-Phase-6 scope and admission record

Pre-Phase-6 establishes the canonical developer-facing application entry point:

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const MyApp());
}
```

Application code uses the `natively` composition root (ADR-0008). Bootstrap is
transactional, verifies platform-thread/readiness capabilities before native
side effects, and requires the pinned hot-restart hook. Runtime provisioning
uses verified generation directories and atomic active-link replacement
(ADR-0011); legacy real-directory migration is rollback-safe, not crash-atomic.
Verification checks actual Git revision/cleanliness, manifest and engine identity,
Dart executable/version, cache stamps and required artifacts. It does not claim
per-binary cryptographic verification.

`natively create` uses the local pre-release source snapshot in ADR-0010. Every
transitive Natively package and canonical native host is contained in the generated
project. No hosted package release is claimed. Run/build use the managed runtime;
development commands validate their separate stable Dart SDK. `test --native` is
unsupported and exits nonzero. See `docs/CLI.md` for exact contracts.

Local repair evidence includes canonical Dart 3.13.2 repository verification,
cold runtime provisioning, outside-repository dependency resolution, Android
debug/release APK builds, iOS simulator build, emulator instrumentation and
`RunnerTests.testCounterUIKitRoundTripRetainsObjects`. The updated GitHub workflow
has **NOT VERIFIED** remote execution, so the gate remains in review. Detailed
commands and limitations are in `docs/reports/pre_phase_6_repair_evidence.md`.

The Counter's 200 × 120 bootstrap viewport and test-only two-slot fixture remain
experimental limitations. General viewport/environment updates, public Flex/Row/Column,
signing/release distribution and public package publication are not established here.
No feature is promoted to supported.

## Phase 6 scope and admission record

Phase 6 introduces native text measurement and foundational text styling for `Text`,
eliminating character-count/average-character-width heuristics in production while
preserving Dart ownership of structural layout.

Foundational `TextStyle` is admitted with explicit property classification:
- **Measurement-affecting**: `fontSize` (default 14.0), `fontWeight`, `fontStyle`, `fontFamily`. Changing any of these invalidates metric identity (`hasSameMetrics == false`), requiring a new measurement (or cache lookup) and structural relayout.
- **Render-only**: `color`. Changing only color retains identical metric identity (`hasSameMetrics == true`), preserves cached intrinsic measurement, bypasses structural layout, and emits only an incremental `textColor` property mutation to the live platform control (`UILabel` / `TextView`) with stable `NativeNodeId`.

Measurement execution model (ADR-0012):
- **Synchronous layout contract**: Layout requires text size, measurement is resolved, layout finalises deterministically. No `Future<Size>` or post-mount geometry pop-in is exposed.
- **Dart-side bounded LRU caching**: `MeasurementCache` caches intrinsic `Size` keyed by text content, `TextMetricsIdentity`, max width, and environment identity. Cache hits require 0 FFI calls and execute in pure Dart memory. Timing is workload-dependent; synthetic results are not native measurement profiles.
- **Batch-oriented transport**: An explicit `measureBatch` of independently constrained requests deduplicates equal misses and resolves the unique misses in one binary FFI handoff (`natively_ios_measure_text` / `natively_android_measure_text`) using wire protocol v1 (`NATM` / `NATR`). Generic recursive leaf layout resolves each miss synchronously and does not automatically coalesce arbitrary leaves (ADR-0012).
- **Shared native style resolution**: `NativelyTextStyleResolver.swift` on iOS and `NativelyTextStyleResolver.kt` on Android are shared between measurement routines and live control configuration (`UILabel` / `TextView`), preventing metric drift.

Tests: `test/layout/text_measurement_regression_test.dart` (color no-remeasure, font size remeasure, content remeasure, cache reuse, batched misses); `packages/natively_layout` test suite; `packages/natively_ffi` wire protocol tests; macOS Swift host tests (`NativelyIosTests.swift`, 21 tests); Android Robolectric tests (`NativelyMeasurementHostTest.kt` and the other host suites); real Counter RunnerTests and Android connected instrumentation, including comparisons with UIKit/TextView wrapping. See `docs/reports/phase_6_repair_acceptance.md` for executed evidence.

Public Flex/Row/Column (Phase 7), box decoration/Container composition (Phase 9), live environment propagation (Phase 10), read-only text selection (Phase 12), and text input/editing (Phase 13) remain outside this phase. No feature is promoted to `supported`.

Phase 6 repair limitations: Android uses display density, not system SP scaling, until Phase 10 supplies live environment invalidation. Public line limits, wrapping controls, locale/direction, letter spacing, line height, and text editing are not admitted. Native platform font substitution remains platform-dependent. Representative physical-device native measurement profiling remains open as PERF-006.

## Phase 7 scope and admission record

Phase 7 implements Natively's Flex layout system: `Flex`, `Row`, `Column`, `Flexible`, `Expanded`, `Axis`, `FlexFit`, `MainAxisSize`, `MainAxisAlignment`, and `CrossAxisAlignment` (ADR-0013).

Ordinary finite-axis overflow is treated as a valid layout result rather than a
structural exception. `FlexLayoutNode` records the overflow amount/physical edge
and prints a `[Natively.Layout]` diagnostic to the debug console. Phase 7 does
not add an on-screen overflow stripe; visual debug decoration is deferred. Wide
non-flex Row children therefore retain
Flutter-compatible unbounded main-axis measurement semantics; developers should
use `Flexible`/`Expanded` when children must share a finite Row width.

Failed rebuild/layout work remains scheduled for deterministic retry. Native
materialisation rejects unresolved geometry, so a developer-facing layout error
cannot cascade into a secondary `LayoutNode.size` assertion after hot reload.

Semantics implemented:
- **Pure Dart structural layout**: Implemented in `packages/natively_layout` via `FlexLayoutNode` and `MultiChildLayoutNode`. Structural layout authority remains strictly in Dart. No Yoga, UIKit Auto Layout, UIStackView, Android LinearLayout, ConstraintLayout, or Compose is used.
- **Proportional space distribution**: Non-flex children are laid out first under appropriate constraints. Remaining main-axis space is partitioned among flex children according to their integer flex factors and `FlexFit` (`tight` or `loose`).
- **MainAxisAlignment**: `start`, `end`, `center`, `spaceBetween`, `spaceAround`, `spaceEvenly`, and `spacing`.
- **CrossAxisAlignment**: `start`, `end`, `center`, `stretch`. `CrossAxisAlignment.baseline` is explicitly unsupported in Phase 7 and throws `UnsupportedError`.
- **Directionality**: Explicit `textDirection` (`ltr`, `rtl`) and `verticalDirection` (`down`, `up`) are supported. `verticalDirection` defaults to `down`. `textDirection` has no implicit LTR fallback: it may remain null for direction-independent layouts and fails deterministically when horizontal ordering or start/end semantics require a direction. Inherited ambient `Directionality` is deferred to Phase 10.
- **Unbounded constraints**: Configurations that require expansion into an unbounded main axis fail loudly. The Flutter-valid shrink-wrap case `MainAxisSize.min` + loose `Flexible` is supported under an unbounded main axis; tight `Expanded` and `MainAxisSize.max` expansion remain errors.
- **Layout-only virtualization**: `Flex`, `Row`, `Column`, `Flexible`, and `Expanded` produce 0 `NativeNode`s and 0 native platform views (`UIView` / Android `View`).
- **Phase 6 text measurement integration**: Flex passes structural constraints to leaf text nodes, composing directly with `IntrinsicMeasurementService`.
- **Mutation minimality**: Layout-only geometry changes (e.g. changing `MainAxisAlignment`, padding, or flex factor) materialize only affected native frames and emit frame mutations while preserving `NativeNodeId` and native control instances. Flattened native membership/order changes retain the canonical full-materialization fallback for correctness.
- **Explicitly unsupported surface**:
  - `clipBehavior`: unsupported in Phase 7 (clipping pipeline is planned for later rendering phases). Not admitted in public constructors.
  - `textBaseline`: unsupported in Phase 7 (text baseline layout ABI is planned for later text phases). Not admitted in public constructors.
  - `CrossAxisAlignment.baseline`: explicitly throws `UnsupportedError`.
  - Ambient inherited `Directionality`: deferred to Phase 10.

Tests:
- `packages/natively_layout` unit tests (`flex_layout_test.dart`, `flex_unbounded_test.dart`, `flex_property_test.dart`, `flex_direction_test.dart`).
- `packages/natively_widgets` tests (`flex_widget_test.dart`, `flex_text_measurement_test.dart`, `flex_mutation_minimality_test.dart`, `flex_lifecycle_test.dart`).
- `test/native_integration/flex_acceptance_test.dart` (end-to-end Column, Row, Expanded, Flexible, Text, Button tree with native identity preservation).
- 46 Flutter 3.47.2 conformance fixtures in `tool/conformance/fixtures/` covering basic row/column, empty flex, single child, multiple flex factors, loose flexible, tight expanded, mixed fixed/flex, main-axis alignments, cross-axis alignments, stretch, main axis size min, spacing, nested flex, zero-size child, missing direction permutations, and unbounded error handling.
- Full performance benchmark suite in `benchmark/flex_benchmark.dart` verifying $O(\text{affected children})$ scaling and 0 object recreations.
- Canonical test verification (`./tool/verify.sh`).

## Phase 8: Stack

Phase 8 introduces Natively's multi-child overlapping layout system: `Stack`, `Positioned`, `StackParentData`, and `StackFit` (ADR-0014).

Semantics implemented:
- **Pure Dart structural layout**: Implemented in `packages/natively_layout` via `StackLayoutNode` and `MultiChildLayoutNode`. Structural layout authority remains strictly in Dart. No UIKit Auto Layout, UIStackView, Android FrameLayout, LinearLayout, ConstraintLayout, or Compose is used.
- **Two-pass layout algorithm**:
  - Non-positioned children are measured first according to `StackFit` (`loose`, `expand`, `passthrough`). An empty Stack uses finite `constraints.biggest` or falls back to `constraints.smallest`; a non-empty Stack containing only positioned children uses `constraints.biggest` and therefore requires bounded constraints.
  - Positioned children are measured second. An axis is tight only when both opposing edges are supplied or an explicit positioned size is supplied; a single edge leaves that measurement axis unbounded.
- **StackFit**: `loose`, `expand`, `passthrough` matched against the Phase 8 Stack oracle profile (Flutter 3.44.8 / Dart 3.12.2).
- **Alignment**: Absolute alignments (`topLeft`, `topCenter`, `topRight`, `centerLeft`, `center`, `centerRight`, `bottomLeft`, `bottomCenter`, `bottomRight`). Applied to non-positioned children and partially positioned children along unpositioned axes.
- **Partially positioned children**: Children may be positioned along arbitrary combinations of edges (e.g. `left` only, `right` + `bottom`, `left` + `width`, `top` + `height`).
- **Incompatible parameter validation**: The public `Positioned` constructor asserts on conflicting combinations (`left` + `right` + `width`, or `top` + `bottom` + `height`); malformed low-level `StackParentData` is also rejected by the layout kernel as a Natively invariant.
- **Layout-only virtualization**: `Stack` and `Positioned` produce 0 `NativeNode`s and 0 native platform views (`UIView` / Android `View`).
- **Child ordering / overlap**: Dart child list order defines overlapping z-order. Later children appear on top in UIKit (`subviews`) and Android (`ViewGroup`). Native view object identity is preserved across reorders.
- **Mutation minimality**: Local position/size changes preserve native identity and can emit only the affected child's `SetFrameMutation`. The owning Stack currently performs an O(N) layout scan; native materialisation/diff remains proportional to changed frames.
- **Explicitly unsupported surface**:
  - `clipBehavior`: unsupported in Phase 8 (visual clipping is deferred to Phase 9/10). Stack geometry is deterministic regardless of overflow; children positioned outside Stack bounds retain their exact computed geometry without clipping.
  - `PositionedDirectional`: deferred to Phase 10 alongside ambient inherited `Directionality`.

Tests:
- `packages/natively_layout` unit tests (`stack_layout_test.dart`, `stack_property_test.dart`).
- `packages/natively_widgets` tests (`stack_widget_test.dart`, `stack_lifecycle_test.dart`).
- `test/mutation/stack_mutation_minimality_test.dart` (7 minimality and native identity tests).
- `test/native_integration/stack_acceptance_test.dart` (end-to-end Stack layout acceptance).
- Stack conformance fixtures are regenerated through a staged, validate-before-copy flow in `tool/evidence/oracle.dart stack` from the exact Phase 8 Stack oracle profile: Flutter 3.44.8 / Dart 3.12.2, framework `058e0af2c2b57e369d905a03ac9748b0ebf543c6`, engine `0cd610717bde95fd88343c64f81c11ba4e5c0010`. This does not alter the repository-wide Flutter 3.47.2 / Dart 3.13.2 baseline used by non-Stack fixtures.
- 10 performance benchmarks in `benchmark/stack_benchmark.dart`. Local update benchmarks report timings, mutation counts, and native recreation counts; they do not claim uninstrumented per-child visit counts.
- Native unit and integration tests:
  - Swift package tests: `swift test --package-path native/ios` (21 tests).
  - iOS Simulator XCTest: `RunnerTests.testStackNativeLayoutAcceptance()` on iPhone 17.
  - Android JVM unit tests: `./gradlew testDebugUnitTest`.
  - Android connected instrumentation tests: `CounterAcceptanceTest.testStackNativeLayoutAcceptance()` on Android emulator.
- Generated app acceptance: `./tool/accept_generated.sh ios --warm` and `./tool/accept_generated.sh android --warm`.

### Standalone IndexedStack

`IndexedStack` is **experimental**. Its const constructor exposes
`key`, `alignment = AlignmentDirectional.topStart`, nullable `textDirection`,
`clipBehavior = Clip.hardEdge`, `sizing = StackFit.loose`, nullable
`index = 0`, and `children = const <Widget>[]`. All children stay mounted and
take part in Dart Stack layout while only the indexed child is visible and
eligible for native input, accessibility, focus and primary-scroll selection.
Null hides all children. Empty children allow the default index or null. Other
out-of-range indices throw. Compatible keyed moves retain state according to
ordinary Natively reconciliation.

Positioned geometry overflow applies the requested supported native clip.
The existing rectangular clip-quality limits apply. A branch change preserves
the native views and ends editing only when the outgoing subtree owns focus.
Revealing a child issues no focus request. Hits on the stack's own blank
surface pass through to siblings behind it. A branch can provide a Scaffold
AppBar. On iOS a route has at most one active AppBar, and UIKit adjusts the
route's safe area when a branch switch shows or hides the bar. On Android the
retained branch owns its toolbar. A branch AppBar can supply AppBarSearch.
Only the visible branch can open its editor or receive its input. Switching
away dismisses the editor and follows the existing result-retention option.
On Android a direct branch Scaffold can also supply a large collapsing
AppBar, with or without Search. A widget that resolves to a large AppBar
keeps the existing static toolbar projection. Android medium collapsing
AppBars and separately attached route presentations in branches remain
outside this slice.
[API and device evidence](tasks/indexed_stack_2026-11-19/README.md).
[Branch AppBar validation](tasks/indexed_stack_2026-11-19/branch-appbars.md).

## Phase 9: Box Decoration and Container Composition

Phase 9 establishes Natively's generic box rendering and container composition model (`Container`, `DecoratedBox`, `BoxDecoration`, `Transform`, clipping) (ADR-0015).

Semantics implemented:
- **Pure Dart structural composition**: `Container` composes existing layout and decoration primitives (`LimitedBox -> Align -> Padding -> decoration-derived clip -> DecoratedBox -> ConstrainedBox -> Padding margin -> Transform`). Structural layout authority remains strictly in Dart; no UIKit Auto Layout, UIStackView, Android LinearLayout, ConstraintLayout, Compose, or Yoga is used.
- **Layout-only virtualization**: An unadorned `Container` produces 0 `NativeNode`s and 0 native platform views (`UIView` / Android `View`).
- **Proxy layout nodes**: `DecoratedBox`, `Transform`, `ClipRect`, `ClipRRect`, and `ClipOval` use `ProxyLayoutNode` for single-child pass-through layout without altering child geometry. Generic `ClipPath` is not a public Phase 9 primitive.
- **Visual decoration model**:
  - `BoxDecoration`: background colour, `Border` (`BorderSide`), `BorderRadius` (`Radius`), `BoxShape` (`rectangle`, `circle`), normal `BoxShadow` (blur, spread, offset, color), clamp `LinearGradient`/`RadialGradient`/full-turn `SweepGradient`, `DecorationImage` with `ImageProvider` hierarchy (`NetworkImage`, `AssetImage`, `FileImage`, `MemoryImage`), `Container.foregroundDecoration`; `backgroundBlendMode` is deferred in Phase 9.
  - `BoxShape.circle` paints a centered circle with a diameter equal to the shorter side of the box. Oversized rectangular corner radii scale proportionally to fit the adjacent edges. The decoration's shape leaves child layout and clipping to their own primitives.
- **Clipping infrastructure**: `ClipRect`, `ClipRRect`, `ClipOval`, decoration-derived clipping, and resolution of Phase 8 `Stack.clipBehavior`. Phase 9 admits clipping geometry only: `Clip.hardEdge` and `Clip.antiAlias` normalise to the same native clip operation, while exact clip-quality fidelity and `Clip.antiAliasWithSaveLayer` are deferred.
- **Transform support**: `Transform` (.rotate, .translate, .scale, alignment) backed by 4x4 column-major matrix storage (`Matrix4`) for finite 2D rotation/translation/non-uniform scale/reflection matrices only.
- **Mutation minimality and native identity**:
  - Render-only changes (colors, gradients, shadows, borders with zero padding change) preserve `needsLayout == false`, avoid layout invalidations, avoid native object recreations, and emit minimal `SetPropertyMutation`s.
  - Geometry-affecting changes (margin, padding, border width changes) invalidate only the necessary layout scope and emit minimal `SetFrameMutation`s.
- **Explicitly unsupported surface**:
  - `ShapeDecoration` color↔gradient interpolation: unsupported in Phase 9 (`gradient.dart` `Gradient.fromColor()` added in Flutter 3.47.2 commit `b79192e7...` for `ShapeDecoration` is explicitly outside Phase 9 scope).
  - Apple Liquid Glass: strictly deferred to Phase 15.
  - Generic arbitrary `ClipPath`/`CustomClipper`, `Clip.antiAliasWithSaveLayer`, non-normal `BoxShadow` blur styles, and `DecorationImage.matchTextDirection` are deferred and fail explicitly.
  - `backgroundBlendMode` is deferred entirely in Phase 9 and any non-null value fails explicitly.
  - Gradient `TileMode.repeated`, `mirror`, and `decal`; radial focal/focalRadius; and partial sweep ranges are rejected. `GradientRotation` is the only admitted `GradientTransform`.
  - Perspective, 3D, and sheared `Matrix4` values and `transformHitTests: false` are rejected.

Tests:
- Geometry tests: `packages/natively_geometry/test/geometry_test.dart` (29 tests).
- Layout proxy & constraints: `packages/natively_layout/test/` (268 passing layout tests).
- Widget integration & lifecycle:
  - `packages/natively_widgets/test/box_decoration_test.dart` (8 tests).
  - `packages/natively_widgets/test/clipping_test.dart` (5 tests).
  - `packages/natively_widgets/test/transform_test.dart` (5 tests).
  - `packages/natively_widgets/test/container_widget_test.dart` (7 tests).
  - `packages/natively_widgets/test/container_lifecycle_test.dart` (3 tests).
  - `packages/natively_widgets/test/container_mutation_minimality_test.dart` (3 tests).
- Container conformance fixtures: 10 fixtures generated by `tool/flutter_container_oracle/generate.dart` against the exact Phase 9 Container oracle profile: Flutter 3.44.8 / Dart 3.12.2, framework `058e0af2c2b57e369d905a03ac9748b0ebf543c6`, engine `0cd610717bde95fd88343c64f81c11ba4e5c0010`.
- Independent upstream verification: Core upstream files for `Container`, `BoxDecoration`, `Decoration`, borders, border radius, `BoxShadow`, `DecorationImage`, clipping, `BoxFit`, and proxy render objects are byte-for-byte identical between Flutter `3.44.8` and `3.47.2`. Relevant `Clip` widgets and `Transform` executable implementation are unchanged. One known upstream difference in `gradient.dart` (`Gradient.fromColor()`) affects only `ShapeDecoration` color↔gradient interpolation (`b79192e7...`), which explicitly does not affect `BoxDecoration` and is not part of the admitted Phase 9 surface. Equivalence is strictly limited to the Phase 9 behaviours actually verified.
- Performance benchmarks: `benchmark/box_decoration_benchmark.dart` (100 unadorned Containers, 100/1000 DecoratedBoxes, render-only color mutations, Transform, ClipRRect).
- Native host test suites:
  - iOS Swift tests: `swift test --package-path native/ios` (22 tests passing).
  - Android JVM unit tests: `./gradlew testDebugUnitTest` passing.
- Generated app acceptance: `./tool/accept_generated.sh ios --warm` and `./tool/accept_generated.sh android --warm`.

## Phase 10: Environment, Viewport, Insets, Orientation, and Directionality

Phase 10 establishes Natively's environment observation and propagation architecture (ADR-0016). The v2 root description below is historical: Phase 15A extends the existing root query/events to v3 (192 bytes), while route metrics remain v2 (176 bytes).

Semantics implemented:
- **Pure Dart structural layout and dependency ownership**: Native UIKit and Android hosts observe and report environmental metrics (viewport dimensions, safe area insets, device pixel ratio, text direction). Dart owns structural layout, dependency propagation, SafeArea calculation, directional geometry resolution, and resulting native frames. No native layout managers or Auto Layout systems take responsibility for layout.
- **Deterministic 176-byte binary wire protocol (`NATE` v2)**:
  - Compact exact-size packet: Magic (`0x4554414E`), version 2, viewport/DPR, 4x padding, 4x viewPadding, 4x viewInsets, orientation, textDirection, 4x systemGestureInsets, and textScaleFactor.
  - Strict semantic validation: rejects wrong-size/trailing data, NaN/infinity, non-positive viewport dimensions, negative insets, non-positive DPR/text scale, invalid enums, orientation/viewport disagreement, and any root inset tuple that violates `padding = max(0, viewPadding - viewInsets)`.
  - Synchronous query at bootstrap: `natively_ios_get_environment` / `natively_android_get_environment` queried synchronously before initial layout. All arbitrary production geometry fallbacks (including 400x800) are removed; missing or non-positive native viewport dimensions fail loudly with an explicit `StateError`.
  - Asynchronous event updates: dynamic changes dispatched via `__natively_environment__` through `FfiEventBridge`.
  - Host-side deduplication prevents redundant Dart-side invalidation.
- **Granular dependency propagation (`InheritedModel`)**:
  - `InheritedWidget` and `InheritedModel` introduced into `natively_framework`.
  - `MediaQuery` extends `InheritedModel<_MediaQueryAspect>`.
  - Granular accessors: `MediaQuery.sizeOf(context)`, `paddingOf`, `viewPaddingOf`, `viewInsetsOf`, `systemGestureInsetsOf`, `orientationOf`, `devicePixelRatioOf`, and `textScaleFactorOf`.
  - When insets change, size-only consumers do not rebuild.
  - Flutter 3.47.2 coupled removal semantics: `removePadding` adjusts `viewPadding`, `removeViewInsets` adjusts `viewPadding`, and `removeViewPadding` zeroes both.
- **Directionality and Directional Geometry**:
  - `TextDirection` (`ltr`, `rtl`) and `Directionality` widget (`InheritedWidget`).
  - `EdgeInsetsDirectional` (`start`, `top`, `end`, `bottom`) and `EdgeInsetsGeometry` resolving against ambient `TextDirection`.
  - `AlignmentDirectional` (`start`, `end`, `topStart`, `centerStart`, etc.) resolving against ambient `TextDirection`.
  - Missing `TextDirection` during directional geometry resolution asserts loudly rather than silently defaulting to LTR.
  - `Padding`, `Align`, `Container`, `Stack`, and `Transform` resolve directional geometry transparently against ambient `Directionality`.
  - `Stack.alignment` defaults to `AlignmentDirectional.topStart` and accepts explicit `textDirection`.
  - `PositionedDirectional`: pure virtual `ParentDataWidget<StackParentData>`, 0 `NativeNode`s, 0 native wrapper views, preserves native child identity.
- **SafeArea Virtual Composition**:
  - Pure Dart composition wrapping computed `Padding`.
  - Reads `MediaQuery.paddingOf(context)` (and `viewPaddingOf(context)` when `maintainBottomViewPadding` is true) for its own geometry.
  - Uses the canonical `MediaQuery.removePadding(context: ...)` transformation so the complete descendant media snapshot remains current across viewport, DPR, text-scale, gesture-inset, and IME changes.
  - Filters requested edges (`left`, `top`, `right`, `bottom`, `minimum`) and prevents nested SafeAreas from double-consuming padding.
  - 0 `NativeNode`s of its own.
- **Native Host Implementation**:
  - iOS: `NativelyIosHost` observes root view bounds, screen scale, `safeAreaInsets`, Dynamic Type changes, and keyboard frame/hide notifications. Edge-attached keyboard occlusion is reported as `viewInsets`; transient zero-sized roots are not dispatched.
  - Android: `NativelyAndroidHost` and `NativelyViewGroup` observe bounds and platform `android.view.WindowInsets` (`systemBars or displayCutout` for `viewPadding`, `ime` for `viewInsets`, `systemGestures` for `systemGestureInsets`, `padding = max(0, viewPadding - viewInsets)`) plus `Configuration.fontScale`. Edge-to-edge window display is enabled in `MainActivity`, and `adjustNothing` prevents IME visibility from redefining the root viewport. Deterministic layout barrier (`OnLayoutChangeListener`) ensures Dart engine starts only after root container has measured non-zero bounds.
- **Explicitly unsupported / deferred surface**:
  - Native text-input editing controls, focus, selection, composing ranges, and IME command/state ownership remain deferred to Phase 13. Environment-level keyboard occlusion (`viewInsets`) is supported in Phase 10 and is independent of the future text-input control API.
  - System orientation locking / preferred orientations API deferred.
  - Platform brightness is now experimental in Phase 15A Stage 1. Liquid Glass and the full styling catalogue remain deferred to Phase 15 Stage 3.

Tests / verification:
- This Phase 10 surface includes targeted coverage for NATE v2 validation, InheritedModel aspect shadowing, SafeArea descendant MediaQuery freshness, text-scale measurement invalidation, directionality, and native environment encoding.
- After changing the environment protocol or host lifecycle code, rerun the Dart/framework/widget/FFI/bootstrap suites, Swift tests, Android JVM + connected tests, generated-app acceptance, and environment benchmarks before recording pass counts.
- Do not treat the pre-repair pass counts as evidence for this post-review patch until that matrix has been rerun.

## Phase 12: Native read-only text selection and clipboard support

Phase 12 establishes Natively's native read-only text selection, platform clipboard, and rich text architecture (ADR-0020).

8 November 2026 Text-only amendment: the historical Phase 12 mapping below is
superseded for ordinary Text/Text.rich by ADR-0012's resolved-paragraph contract.
Text uses a bounded NativeParagraph allocation with a passive UILabel (iOS, ADR-0050)/TextView
paint child, DefaultTextStyle, style inherit/overflow, per-widget TextScaler or
deprecated scalar, softWrap, all four overflow modes and inherited maxLines.
Native paragraph kind6/capability2 supplies metrics; clip remains capability1
compatible. Native shaping/paint and ancestor clipping remain authoritative. This does not
extend SelectableText/TextField or native button/plain-title projections.
[Current implemented scope, independent tests and limits](tasks/native_text_line_limits_2026-11-08/README.md)
and [complete pinned API inventory](tasks/native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md)
are authoritative for that amendment. Full Text compatibility is not complete.
The remaining Phase 12 descriptions are historical where this amendment differs.

18 November 2026 application ownership amendment. The experimental
`TextWithTrailing` widget and its dedicated layout primitive are withdrawn.
The existing passive plain `SelectableText` leaf provides final-line metrics
on hosts with paragraph capability 1. Chat owns the footer layout. Older
hosts and interactive or rich text retain their existing measurement path.
[ADR-0012 application ownership amendment](adr/0012-native-text-measurement-and-styling.md#application-ownership-amendment--18-november-2026)

Phase 12 explicitly provides:
- plain read-only text (`Text`)
- rich read-only text (`Text.rich`, `InlineSpan`, `TextSpan`)
- plain selectable text (`SelectableText`)
- rich selectable text (`SelectableText.rich`)
- clipboard (`Clipboard`)

Semantics implemented:
- **Genuine native selection ownership**:
  - Selection, handles, magnifiers, and contextual menus are owned entirely by the native platforms. Natively never custom-renders selection highlights, handles, or action menus.
  - iOS: implemented via UIKit `UITextView` with `isEditable = false`, `isSelectable = true`, `isScrollEnabled = false`, zero container insets/padding, and clear background. Provides canonical iOS selection gestures, loupe magnification, and UIMenuController / UIEditMenuInteraction contextual actions while strictly preventing keyboard invocation and text editing.
  - Android: implemented via `TextView.setTextIsSelectable(true)` with zero padding and disabled font padding. Provides native selection handles, floating ActionMode contextual menus (Copy, Select All), and accessibility while remaining read-only.
- **Ordinary Text remains non-selectable**:
  - Plain `Text(...)` and `Text.rich(...)` continue to map to non-selectable `UILabel` on iOS and non-selectable `TextView` on Android. This preserves lightweight rendering and avoids unexpected gesture interception on non-selectable text widgets.
- **Unified rich text architecture**:
  - `InlineSpan` (abstract) and `TextSpan` (text, children, style).
  - Single source of truth: `FlattenedText.fromSpan` recursively flattens the span tree, resolves style inheritance, coalesces adjacent identical runs, and tracks UTF-16 code unit offset ranges.
  - Generates `TextRunMetrics` for `natively_layout` measurement and `NativeAttributedText` for `natively_native_model` mutations.
  - Render-only properties (e.g. `color`) are separated from layout metrics (`fontSize`, `fontWeight`, `fontStyle`, `fontFamily`). Changing a span's color updates the native view in-place via `SetProperty` without marking layout dirty or remeasuring.
  - Fast path: Plain `Text` and `SelectableText` avoid span allocations and continue using simple string properties.
- **Native binary wire protocol and measurement**:
  - Wire protocol opcode `0x07` (`SET_PROPERTY`) supports value tag `0x08` (`ATTRIBUTED_TEXT`) with explicit bounds and UTF-8 string validation.
  - Native measurement protocol `NATM` v2 adds optional styled measurement spans per request. Native hosts (`native/ios` and `native/android`) accept both v1 and v2.
  - iOS host maps rich text to `NSAttributedString` on `UILabel` and `UITextView`. CoreText / UIKit measurement measures mixed-style runs.
  - Android host maps rich text to `SpannableStringBuilder` with `AbsoluteSizeSpan`, `CustomTypefaceSpan`, and `ForegroundColorSpan`. Android `StaticLayout` measures mixed-style runs.
- **Native view identity and selection preservation**:
  - Compatible widget rebuilds preserve the same `NativeNodeId` and native view instance (`UITextView` on iOS, `TextView` on Android).
  - Unrelated parent rebuilds do NOT recreate or replace the native control instance, allowing active platform selections to survive across application state changes.
  - Property updates (`text`, `textColor`, `fontSize`, `fontWeight`, `textAlign`) mutate properties in-place without native view recreation. The logical `text` property accepts either plain `STRING` or rich `ATTRIBUTED_TEXT` values.
  - Native selection spans naturally across multiple styled runs within a single `SelectableText.rich` control.
- **Flutter-like API fidelity**:
  - `SelectableText(String data, ...)` and `SelectableText.rich(TextSpan textSpan, ...)`. The Phase 12 admitted constructor surface is `key`, `style`, `textAlign`, `textDirection`, `enableInteractiveSelection`, `onTap`, and `semanticsLabel`, plus the positional content argument; `selectionEnabled` mirrors `enableInteractiveSelection`.
  - `Text(String data, ...)` and `Text.rich(InlineSpan textSpan, ...)`. The admitted shared surface includes `key`, `style`, `textAlign`, `textDirection`, `semanticsLabel`, and experimental `maxLines` (8 November amendment). Positive signed-32-bit values cap native lines; null/clearing is unlimited. The existing UILabel/TextView and native measurement owners clip overflow without ellipsis and retain full accessibility text. [Contract and independent evidence](tasks/native_text_line_limits_2026-11-08/README.md).
  - `InlineSpan` / `TextSpan` admit `style`, `text`, and recursive `children`. Flutter span-level `recognizer`, mouse-hover callbacks/cursors, per-range semantics labels/identifiers, locale, and `spellOut` remain not admitted until a genuine cross-platform native mapping is proven.
  - `enableInteractiveSelection` maps directly to `UITextView.isSelectable` and Android `TextView.setTextIsSelectable`; toggling it does not change the logical/native control type or force view recreation.
  - `onTap` uses native event delivery. On iOS its gesture recognizer does not cancel `UITextView` touches, preserving native selection gestures.
  - `semanticsLabel` maps to `accessibilityLabel` on iOS and `contentDescription` on Android.
  - The complete Flutter 3.47.2 constructor/property audit is recorded in `docs/API_FIDELITY.md`. Missing parameters are explicitly classified as deferred or not admitted; omission alone never means unsupported.
  - The closure audit also covers Flutter `TextStyle`, because all four text constructors expose it. The existing `color`, `fontSize`, `fontWeight`, `fontStyle`, and `fontFamily` subset remains deliberate; every omitted Flutter 3.47.2 style field is classified in `docs/API_FIDELITY.md`.
  - Only genuine native-backed properties are exposed; unsupported parameters are omitted rather than throwing runtime errors or pretending to function.
  - `TextAlign` currently admits `left`, `right`, `center`, `start`, and `end`. `start`/`end` resolve dynamically against ambient `Directionality` (LTR/RTL). `justify` remains deferred.
- **Platform clipboard service architecture**:
  - Decoupled platform service pattern: `ClipboardPlatformService` abstract interface in `package:natively_foundation`.
  - `FfiClipboardService` in `package:natively_ffi` calls direct C ABI exports (`natively_ios_clipboard_*` on iOS, `natively_android_clipboard_*` on Android).
  - Injected during canonical bootstrap `runApp` into `Clipboard.instance`.
  - Programmatic API: `Clipboard.setData(ClipboardData(text: ...))`, `Clipboard.getData(Clipboard.kTextPlain)`, `Clipboard.hasStrings()`.
- **SelectionArea and SelectableRegion evaluation & decision**:
  - Evaluated and intentionally not admitted. Neither UIKit nor Android provides native cross-view selection spanning multiple distinct views. Implementing `SelectionArea` would force Natively to implement custom selection handles and overlays, directly violating Core Design Principle 1.
- **WidgetSpan evaluation & decision**:
  - Not admitted at this time. Inline widgets within text spans require subview embedding, bidirectional layout negotiation, and attachment lifecycles, and no acceptable cross-platform native mapping has yet passed the capability gate.
- **Explicitly unsupported / not-admitted surface**:
  - `WidgetSpan`, `SelectionArea`, `SelectableRegion`. These are not automatic future roadmap work; each requires a proven native capability before reconsideration.
  - Flutter `selectionColor` is not admitted for `SelectableText`: Android has a direct highlight-colour API, but UIKit has no equivalent simple `UITextView` property with the same contract. Natively preserves each platform's native selection colour rather than custom-rendering a replacement.
  - Flutter custom `selectionControls`, selection-height/width painting styles, `contextMenuBuilder`, cursor-painting knobs, drag-start policy, scroll physics/behaviour, and magnifier configuration are not admitted because they describe Flutter-owned interaction/painting systems rather than the platform-native selectable control.
  - `focusNode`, `autofocus`, and `onSelectionChanged` are deferred to the Phase 13 focus/selection model; per-widget `TextScaler` fidelity is deferred to Phase 15 adaptive typography.
  - Editable text and keyboard/IME work belongs to Phase 13; see the experimental TextField and formatter admission below. A public `EditableText` remains unadmitted.

## Phase 13: Native text input

Phase 13 admits an experimental native `TextField` vertical slice on both
platforms. The supported public subset is: controller, focus node, single-line
and multiline placeholder decoration with independent native hint styling, explicit
fill, editor-owned native content insets, none/underline/outline borders with
enabled/focused/disabled fallback, keyboard type (including numeric options), input
action with platform validation, capitalization, the existing native text-style
subset, alignment/direction, read-only, autofocus, secure entry, autocorrect,
suggestions, `minLines`/`maxLines` fixed, growing, or unbounded multiline sizing,
native multiline selection and scrolling, native-backed
`scrollPadding` focused-editor reveal above keyboard `viewInsets`, changed/submitted/
editing-complete callbacks, enabled state, select-all-on-focus, tap, and focus
request gating.

Multiline iOS hints use a non-interactive label owned by the native editor;
Android retains `EditText.hint`. Finite `maxLines` with omitted `minLines`
reserves a fixed viewport; explicit `minLines` permits growth up to that maximum.
These APIs remain experimental: Android manual interaction and iOS large-paste
selection-handle dragging are still incomplete. Passing geometry and lifecycle
tests do not establish those manual requirements; the evidence and broader
UIKit test failures are recorded in `docs/tasks/multiline_editor_correctness.md`.

Focused-editor reveal is an ABI v3 `EnsureVisibleMutation`. Dart supplies
content-space geometry; the native scroll host uses its actual offset, leaves
already-visible editors untouched, animates minimum movement over 250 ms with
ease-out, and owns a temporary keyboard-only end range for the final editor.
That range is removed only after keyboard-hidden state and is safely clamped.
The former one-shot scroll-offset query ABI does not exist. Scrollables also
admit `ScrollViewKeyboardDismissBehavior.manual/onDrag/interactive`; iOS uses native immediate drag
dismissal (`.onDrag`) and Android requests IME hide only after touch slop.

With iOS AppBar content capability 5, a direct unbounded multiline Scaffold
body uses its existing native editor for the managed AppBar scroll association.
Explicit `extendBodyBehindAppBar: true` preserves raw underlap. An enclosing
scroll view still owns its viewport and can reveal the focused caret of a
multiline field taller than that viewport. Android and older iOS hosts keep
their previous direct-body mapping.

Selection, caret, handles, context menus, composition, autocorrect, keyboard and
IME remain owned by `UITextField`/`UITextView` and `EditText`. `onEditingComplete`
runs before `onSubmitted`; default completion clears composing state and resigns
focus for completion actions. `next`/`previous` traverse eligible mounted text
editors in deterministic logical preorder with default closed-loop edge
behavior, skipping disabled, removed/unmounted, and widget- or node-level
`canRequestFocus == false` fields. The transfer precedes `onSubmitted`, keeps
the IME active, and preserves the retained platform editors and selection.
Selection is replayed once from the destination controller after responder
acquisition; ordinary live selection remains native-owned.
Compatible updates preserve the platform object. Editable controls are
intentionally not recycled between logical nodes.

Phase 13 also admits experimental framework-owned forms and native autofill:
`Form`, `FormState`, `FormField<T>`, `FormFieldState<T>`, `TextFormField`,
`AutovalidateMode`, `AutofillGroup`, `AutofillGroupState`,
`AutofillContextAction`, and the explicitly listed `AutofillHints` subset in
`docs/API_FIDELITY.md`. Forms provide deterministic dynamic registration,
save/reset/clear-error/whole-form and granular validation, disabled-field
autovalidation gating, and accessible basic error text. `TextFormField`
composes the existing retained `TextField`; validation never creates a second
editor or changes its native identity.

Autofill hint null disables participation; an empty iterable enables native
inference. Android API 26+ applies the mapped hint array and commits/cancels via
`AutofillManager`. iOS applies the first hint as `UITextContentType`, matching
the platform behaviour used by Flutter. Native autofill updates take the same
single native-first edit path as typing, including controller, selection,
validation, and `onChanged`, without a Dart property echo. Only a topmost
`AutofillGroup` finishes the shared context on disposal.

Experimental input formatting is admitted through `TextField` and
`TextFormField`: `inputFormatters`, `maxLength`, `maxLengthEnforcement`, and
`TextField.noMaxLength`. `TextInputFormatter` (including `withFunction`),
`FilteringTextInputFormatter`, `LengthLimitingTextInputFormatter` and
`MaxLengthEnforcement` use complete editing values and Unicode graphemes.
Accepted native edits are not replayed; corrections use ADR-0022. Programmatic
controller assignments bypass formatters. Counter UI is not admitted.

Deferred: `expands`, restoration/state controllers, spell-check configuration,
locale hints, and rich-content insertion. `AutovalidateMode.onUnfocus` is
present only to fail loudly until a generic focus-tree contract is admitted.
Autofill hint constants outside the audited subset are not admitted.

Decoration/style updates retain the editor object, `NativeNodeId`, text,
selection, composing range, focus, and IME session. Text metrics and
`contentPadding` participate in Dart-owned intrinsic geometry and map to the
same editor's native content inset. Fill and borders belong to that editor when
no suffixIcon is supplied. ADR-0022's 7 November amendment admits an experimental
suffixIcon widget slot: a passive native decoration parent shares fill/borders
around disjoint native editor/accessory allocations. Its default suffix minimum
is 48, constrained by the parent; RTL reverses the logical trailing allocation.
No automatic IconTheme, suffixIconColor/constraints or other accessory slots are
admitted. Compatible accessory updates and clearing preserve the native editor.

The admitted decoration surface also includes `isCollapsed` and the supported
subset of `InputDecoration.collapsed`. Omitted padding on an outlined field is
normalized to Flutter 3.47.2's observable 56-pixel outer minimum and centered
16-pixel content inset on both hosts; a collapsed field removes that decoration
minimum and defaults to zero content inset.

On Android, a direct editor without `suffixIcon` and without an applicable
explicit state/general border now retains the native EditText background and
focused/unfocused tint. Live appearance changes preserve the editor, text,
selection, focus and native IME ownership; explicit text/hint/border colors remain
authoritative and removing an override restores the current native default.
The shared suffixIcon decoration keeps its previous fallback underline and can
therefore retain a black default underline in dark mode; style that shared border
explicitly until a separate native-default mapping is admitted. iOS is unchanged.

Experimental Natively extension `TextField.tapTargetSize` defaults to null,
preserving ordinary editor fitting. Explicit padded/shrinkWrap separates native
measured visible decoration height from the native interaction allocation;
padded requests 48 logical units, shrinkWrap adds no floor. Parent constraints
remain authoritative. Line/padding measurement, larger text and multiline growth
remain native; no fixed compact height is imposed. See ADR-0038 C2 and the
[native-control sizing contract](tasks/native_control_sizing_2026-11-07/README.md).

Not admitted: `EditableText`, Material-integrated form error decoration,
custom caret/selection/magnifier/context-menu
rendering, Material labels/helper/error/counter layout, prefix/suffix text,
style, color, and custom-constraint conveniences, baseline-aligned prefix/suffix layout,
error borders, theme-derived fill and padding defaults, floating-label outline
gaps, Flutter border painting/path APIs,
arbitrary `prefixIcon`/`prefix`/`suffix` widget accessories,
Flutter pointer/gesture/editor-internal scroll knobs other than admitted `scrollPadding`, per-field keyboard appearance, independent
smart-dash/smart-quote switches, handwriting/personalized-learning/inline-
prediction switches, and custom obscuring characters. The exhaustive pinned
baseline classification is in `docs/API_FIDELITY.md`.

## Native navigation — accepted experimental Phase 14 subset

| Feature | Status | Scope / remaining proof |
|---|---|---|
| Navigator / NavigatorState | experimental | Explicit `onGenerateInitialRoutes`; `initialRoute` passed only to that factory; nearest/root `of`/`maybeOf`; static/instance typed `push`, `pop`, `canPop`. Staged entries are excluded from committed queries. Rapid identical pending pushes share one result future, and repeated pops of the same departing top route are ignored. |
| Route / RouteSettings | experimental | Settings metadata, navigator association, committed `didChangeNext`/`didPopNext` lifecycle hooks, typed `popped`, committed `isActive`/`isCurrent`/`isFirst`/`hasActiveRouteBelow`. Results settle once; native release precedes retirement and owner-invoked `dispose()` (overrides must call super). Scoped teardown uses the accepted ADR-0025 retirement lifecycle. |
| NativePageRoute<T> | experimental | Natively-specific `builder` and optional `settings`; retained page content with native UIKit/FragmentManager transitions. No MaterialPageRoute/Flutter overlay promise. |
| Native page, modal and sheet presentation / native Back | experimental | The existing `NavigationPresentation` values map to UIKit page/modal/sheet and Android FragmentManager/Material presentation. Android sheets use stock BottomSheetDialog ownership and a separate native measurement offer: short Dart content can wrap, expanding content can fill, and changing content returns its extent through ordinary layout (ADR-0023, 2026-11-19). An expanding body may extend below the initial collapsed fold and becomes reachable through native expansion; visible MediaQuery bounds/insets remain separate from the offered layout maximum. Native Back, interactive page cancellation/completion, Android predictive Back, and the exercised native sheet dismissal paths retain native interaction ownership. Accepted evidence and platform limits are recorded in the Phase 14 navigation and scoped-retirement records; no arbitrary Flutter transition or presentation styling is admitted. |
| Scoped Navigator ownership and retirement | experimental | Logical removal disables old actions immediately; native-owned branches remain leased until exact terminal release. Results and State disposal occur once, with release-before-disposal and descendant/sibling isolation under ADR-0025. This is Element lifecycle behavior, with no public retirement API. It does not admit arbitrary nested-stack coordination. |
| NavigationFailure | experimental | Existing Navigator failure type, exposed through the widgets barrel so application bootstrap can distinguish a superseded ingress request from other navigation errors without crossing package-internal boundaries. |
| NativeApp / NativeApp.router | experimental | Application composition over the existing Navigator; `home` starts an imperative page, while `router` starts from the driver's `defaultLocation`. Both application entry points passed targeted real-host checks on iOS and Android; Phase 14C technical acceptance and project-owner completion approval are recorded. |
| RouterDriver / Router / NativeRoute<T> / NativeRouteState / NavigationPage<T> | experimental | Phase 14C location matching, named generation, immutable decoded builder context, and public configuration/driver values. `NativeRoute.routes` holds nested route declarations. `NativeRoute.presentation` uses the existing `NavigationPresentation.page/modal/sheet` type, defaults to page, and requires a valid base presenter for overlays. `Route<T>` and `NativePageRoute<T>` retain their separate one-use meanings. Phase 14D nullable-string guards receiving `NativeRouteState`, redirects, async resolution, internal original-intent retry and Router-scoped `refreshListenable` are complete with project-owner approval dated 2026-10-07. A redirected typed push/replace retains a private unbound caller result until the intended destination commits; direct route results are unchanged. Unannotated `NativeRoute` declarations admit typed path/name requests under actual returned-value validation. Equivalent nested child spellings and direct incoming page-plus-terminal sheet/modal hierarchies are admitted under the existing presenter and lifecycle rules. `RouterContinuation`, `NavigatorState.redirectContinuation` and `resumeContinuation` are not public; application state notification or `reevaluateRoutes()` triggers retry. Phase 14E framework URI ingress is admitted under the existing Router and Navigator ownership model after project-owner completion approval on 2026-10-08. |
| Framework URI ingress and link configuration | experimental | **ACCEPTED — EXPERIMENTAL** by project-owner approval on 2026-10-08. Cold and warm native callbacks pass through the host-owned delivery store, canonical URI mapping and existing RouterDriver/Navigator transaction lifecycle. The accepted subset covers the configured origin, path prefix, path and query mapping, delivery identity and acknowledgement, and configuration-only zero-edit preparation with native capability negotiation under ADR-0034. Normal physical-device iOS Universal Link association and OS selection on the future production sample application's domain remain **DEFERRED UNDER ADR-0033 — OWNER APPROVED** as N02; controlled scene callbacks do not establish that OS proof. |
| Navigator path/name methods | experimental | `pushPath`/`pushNamed`, `goPath`/`goNamed`, and `replacePath`/`replaceNamed` use the existing Navigator transaction and result ownership. Pure Dart, mounted framework, targeted iOS/Android real-host Router paths and the permanent native gate are recorded; Phase 14C has project-owner completion approval dated 2026-10-06. |
| Unmatched routes and `Router.errorBuilder` | experimental | A valid unmatched application URI opens one ordinary native page on iOS and Android after the Router-wide guard. `errorBuilder` receives the requested application URI with query and fragment after configured HTTPS mapping. Omission shows “Page not found”. Push retains the previous page and cold ingress starts with the fallback as its only route. Invalid defaults, redirect targets, names, and application errors keep their error paths. [ADR-0030](adr/0030-router-location-and-driver-contract.md) |
| Public navigation beyond this subset | planned | Later navigation surface remains outside the accepted Phase 14 scope. N02 physical production-domain iOS Universal Link association and normal OS selection remain deferred under accepted ADR-0033. |

The complete baseline parameter/property classifications and intentional deviations
are in [the Phase 14 API audit](tasks/phase_14_api_audit.md). Omitted parameters
are unavailable at compile time, never silently accepted. Arbitrary mounted
Navigator replacement/removal, full nested native stack coordination and focus
handoff are not admitted by this subset. Nearest/root *scope lookup* is tested;
that is not a claim of complete nested presentation support.

Evidence: two pinned Flutter 3.47.2 behavior-oracle tests, corresponding real-engine
Dart bootstrap tests, existing native adapter suites, and Android API 35 / iOS 26 simulator runtime
first-route/push/pop using only public application APIs. Both verify a typed
result, retained home content and released detail content, followed by a second
push and native-origin back returning null. iOS uses UIKit programmatic pop for
that case; this is not interactive swipe-cancellation evidence. The later
Phase 14 acceptance record supplies the separate interaction and ingress
evidence. Phase 14 completion was approved on 2026-10-08; the admitted subset
does not claim complete Flutter Navigator or Router API compatibility.


### Paired Scaffold navigation shell

`NavigationShell.builder`, `NavigationBranch`, `NavigationBar` and
`NavigationDestination` are **experimental** under
[ADR-0053](adr/0053-scaffold-navigation-shell.md). A Scaffold pairs the direct
shell body with its direct bar. Configure two to five distinct branches in a
fixed order. With `NavigationBranch(routes: [...])`, the first concrete page
path is the default location and supplies identity unless a key is given.
The existing keyed-body declaration is also available. Branch path and name
operations use the local Router. Root Navigator operations and app links use
the app Router. The bar accepts matching `NavigationDestination` entries
with a label and either a default-styled `Icon.adaptive` or capability-gated
passive artwork. The shell starts at index
zero and exposes `currentIndex` and `goBranch`. Paired destinations use the
shared availability, badge, label and appearance policies below.

Native taps and reselections signal the callback once. The app commits a
selection with `goBranch`. Declining an intent preserves the visible branch.
Programmatic activation leaves the callback for actual user intents. A paired
shell inside an ordinary route uses Phase 14 branch and enclosing Navigator
stacks. Each platform uses its own chrome, viewport and native Back lifecycle.

NavigationBar release verification distinguishes Android TalkBack audio,
Android virtual hardware-keyboard events, physical keyboard acceptance,
and native runtime coverage of earlier iOS fallback. The current evidence
and open checks apply to both direct Scaffold compositions.
[NavigationBar release verification](tasks/navigation_bar_release_candidate.md#open-acceptance)

`NavigationBar.ios` is the sole declaration for the experimental
`IOSNavigationBarOptions` in both compositions. The paired bar supports
UIKit mode from iOS 18 and scroll minimization from iOS 26. On Android both
compositions retain Material behavior.
An explicit standalone minimization policy maps to the route-local
controller on iOS 26+ with host capability 3. It uses the existing
expanded standalone bar before iOS 26. On compact iPhone with iOS 27 and
host capability 11, `.onScrollDown` can host the direct Scaffold's one
automatic-inset primary scroll in the published ordinary pane. This lets
UIKit minimize on the first eligible drag after that list mounts. Earlier
hosts and other placements keep the existing sibling observation.
Standalone mode uses capability 4
on iOS 26+. Before iOS 26, standalone `.automatic` follows omission
for the flat destination model, `.tabBar` uses the ordinary expanded
flat selector and `.tabSidebar` falls back to it.
Omitting or clearing either policy uses
UIKit's default. Earlier systems retain their ordinary flat or expanded
presentation. The [release checks](tasks/phase_15_navigation_bar_release_checks.md#apple-first-native-api-sequence)
record the flat mode, rotation, scrolling, legacy standalone footer and
narrow iPad checks.

The compact iOS 26.4 and Android API 37 cases are recorded in the
[implementation and acceptance record](tasks/phase_15_navigation_shell_implementation.md).
Pre-iOS 26 uses the selected UIKit child's actual bounds and overlapping native
tab bar for geometry. Android API 24 and API 37 exercised the routed shell,
including local and root Back. The iPad Pro 11-inch on iOS 26.4 exercised the
regular-width controller, retained navigation and both Back scopes. The
iPhone 17e also exercised rapid selection, decline and recovery during a delayed
first preparation. Pre-iOS 26 device acceptance and spoken accessibility
announcement acceptance remain open.
The first-mount recovery exercised on iOS used a direct imperative branch
Navigator with a previously committed tab. Route-first branches reuse its
exact failed staged single-page recovery path. Android automatic page
rollback covers a failed incoming page over one committed page.

Mounted branch insertion, removal, authored reorder and router-driven
switching across branch shells are deferred. Native sidebar customization
is experimental with explicit `.tabSidebar` on regular iPadOS 27 and
iOS host capability 14. Both modes preserve authored selection indices
and app-owned pages while UIKit manages editing and persistence. Older
hosts and other platforms retain the existing destination declarations.
The [NavigationBar guide](NAVIGATION_BAR.md#uikit-sidebar-customization)
describes stable identifiers and the fixed landing destination.
Compact destination filtering remains a proposed follow-up capability.
[Apple and Material inventory](tasks/phase_15_ios_navigation_bar_api_proposal_2026-11-20.md).
The paired Scaffold and its individual branch Scaffolds can each declare an
AppBar. When both are present, the outer bar stays above the active branch's
bar across tab switches. Android shell-level AppBars use the standard title
size. The paired Scaffold still excludes floating actions and explicit body
extension. Independent actions and accessibility elements inside destination
artwork are outside admission. See [ADR-0053](adr/0053-scaffold-navigation-shell.md#appbars-in-a-paired-shell)
and [ADR-0061](adr/0061-passive-navigation-destination-artwork.md).
The [Flutter 3.47.2 audit](tasks/phase_15_navigation_bar_production.md#complete-pinned-flutter-api-audit)
classifies the remaining appearance properties.

### Standalone NavigationBar

`NavigationBar` is an experimental ordinary Scaffold footer. The app owns
the body, including ordinary widgets and a retained `IndexedStack`. Each
enabled tap or reselect emits one intent. Changing `selectedIndex` applies
selection without an intent. `NavigationDestination.enabled` defaults to
true. A disabled destination or null callback prevents user activation.

Android Material 3 Expressive BottomNavigationView follows the app's
committed index. The Android bar surface includes the effective local bottom
safe area and its destination controls remain above it. Standalone iOS UITabBar commits enabled taps immediately
and preserves that native selection across compatible rebuilds at the same
declared index.

On iOS 26 and later, the floating bottom UIKit bar used directly as a
Scaffold footer overlays an eligible vertical primary scroll along the
active ordinary body path, including beside a detached Search launcher.
The measured rest clearance preserves the bottom safe-area contribution
once. Non-scroll bodies, generic footers, Android and earlier iOS retain
their slot allocation. [Counter and UIKit viewport evidence](tasks/phase_15_ios_standalone_tab_overlay.md).

On iOS 26 and later, a host with detached Search version 1 supports a
final `NavigationDestination.search` in a direct Scaffold footer. It
keeps the app's ordinary body mounted and uses the existing
`AppBarSearch` editor, callbacks and results lifecycle. The native origin
AppBar is hidden while Search owns the presentation and is restored with
the ordinary tab. Earlier iOS, Android and hosts without the capability
use the declared icon and label as an ordinary destination.

The experimental passive illustration mapping in ADR-0061 uses the
existing `icon` and `selectedIcon` fields on hosts advertising
`NavigationBar.supportsComposedDestinationIcons`. Standalone and paired
stock bars use one native destination with the authored image. The
system iOS Search role retains its image and older hosts use an
app-chosen adaptive alternative. Independent input and hardware-only
drawing are outside the passive image contract.

### NavigationBar options

`NavigationBarThemeData.android` is experimental for standalone and
paired Android bars on a host with navigation options capability 2.
`AndroidNavigationBarAppearance` configures the retained MDC indicator
shape, stateful ripple, named active and inactive label resources,
stateful icon and label colors, a shared icon size, and outline shadow
color. Shadow color applies on API 28 and later. Omission and clearing
restore the native and app semantic defaults. Older hosts and UIKit
keep their existing appearance. [Public configuration](NAVIGATION_BAR.md)

Android navigation options capability 3 admits icon-top active indicator
width, height and horizontal margin, item top and bottom padding, and
the native maximum label line count in both compositions. Geometry is
measured by MDC. Null and older hosts keep the stock metrics. Runtime
tests on API 24 and 37 verified live value changes and numeric
reset on retained items. The native truncation caveat and the separate
expanded indicator are described in the [public reference](NAVIGATION_BAR.md).

Android navigation capability 4 adds experimental expanded indicator width,
minimum height and horizontal margin to the same Android appearance in both
bar modes. The width supports fixed, match-available and wrap-content.
MDC applies them in its icon-start layout and supplies defaults at reset.
On API 37, the two native width modes had separate settings with matching
painted widths in the stock and public fixtures. The cold icon-top path
and the older-host projection preserved their native metrics.
[Public configuration](NAVIGATION_BAR.md)

Android navigation capability 5 adds experimental active indicator
visibility, label font scaling, icon-top indicator-to-label padding and
icon-start icon-to-label spacing to the same Android appearance in both
compositions. Omission and clearing restore the independent native
values. API 37 verified retained control identity, system font scaling,
and the two native layouts, including an older capability advertisement.
[Public configuration](NAVIGATION_BAR.md)

`NavigationBarTheme`, `NavigationBarThemeData` and
`NavigationDestinationLabelBehavior` are **experimental**. Both Android bar
modes support Material label modes, destination tooltips, background color,
elevation and indicator color. Explicit bar values win over the scoped bar
theme. UIKit uses system labels, accessibility names, geometry and appearance.
The application palette can supply semantic tab tint on iOS. Additional
per-bar iOS appearance controls remain outside this admission.
Standalone Android also accepts `height` as a preferred content height above
the local bottom inset and `maintainBottomViewPadding` for keyboard insets.
Paired viewports keep their native keyboard and sizing policy.

The experimental `IOSNavigationBarOptions.prominentDestinationIndex`
addresses an ordinary destination in either direct Scaffold composition.
iOS 27 and later map the request to UIKit's native prominence where the
current presentation supports it. Clearing restores the UIKit default.
The option leaves the selected content and callback unchanged. Earlier
iOS and Android keep the ordinary destination. The applicable iOS host
capability is 5 for a paired shell and 6 for standalone.
[Public guide](NAVIGATION_BAR.md#prominent-destination)

The experimental paired `IOSNavigationBarOptions.automaticallyActivatesSearch`
defaults to true. With false, iOS 26+ and host capability 7 open the
authored browse branch, with explicit editor activation and dismissal
that returns to the same branch. Earlier iOS and Android use the
ordinary browse destination and app-provided entry.
[Paired persistent Search](NAVIGATION_BAR.md#persistent-search-in-a-paired-shell)

Explicit false also admits experimental persistent Search on a direct
standalone Scaffold on iOS 26+ with standalone capability 1. The final
authored index selects the app browse body. The existing native editor
and results attach for explicit opening. Dismissal restores that browse
selection. An older standalone host keeps the ordinary authored tab and
its app-provided entry. Omission/true keeps the detached launcher.
[Standalone persistent Search](NAVIGATION_BAR.md#persistent-search-in-a-standalone-scaffold)

The experimental `IOSNavigationBarOptions.bottomAccessory` uses one
retained subtree in both bar modes. On iOS 26+, UIKit supplies regular or
inline placement with host capability 8 for paired shells and 10 for a
direct standalone Scaffold footer. On iOS 18, capability 13 supplies a
transparent 64-point regular placement above the visible stock bottom
tab bar. A qualifying vertical primary scroll may draw behind the
accessory with one resting clearance. Other bodies reserve the space.
iOS 15–17 and iOS 18 with capability 12 use a reserved 52-point strip.
Android, legacy hosts below capability 12 and
non-bottom legacy presentations omit the slot. Ordinary display widgets
and native buttons use the supplied bounds. Keep essential controls in
the app body. The app retains its existing route and selection ownership.
[Paired bottom accessory](NAVIGATION_BAR.md#paired-bottom-accessory) ·
[Standalone bottom accessory](NAVIGATION_BAR.md#standalone-bottom-accessory)

The experimental paired `IOSNavigationBarOptions.sidebarGroup` can
project one route-first branch as a native sidebar group on iPadOS 27
with host capability 9. The existing branch Navigator owns its sections
and Back. Compact iPad, iPhone, Android, older hosts, earlier iPadOS and
standalone bars retain ordinary destinations and the app's in-body
section links. External domain delivery, keyboard and spoken
accessibility have separate acceptance requirements.
[Grouped sidebar branch](NAVIGATION_BAR.md#one-grouped-sidebar-branch)

Both bar modes support destination `enabled` and `badge`. Disabling a
destination prevents user activation and preserves programmatic selection.
Badge strings use each native item. Empty requests a dot and null clears it.
Older iOS ordinary Search destinations use the same item behavior as their
peers. Genuine UIKit Search uses its native badge slot and native compact
clipping. Spoken accessibility and compatibility across all runtime
floors remain open. [Public guide](NAVIGATION_BAR.md).

Android's experimental scoped badge paint uses the existing
`ColorScheme.error` and `onError` roles. A missing or cleared scheme
preserves Material defaults. The native badge value and accessibility
tree remain intact through palette changes.

`IOSNavigationBarOptions.badgeAppearance` is experimental on a host with
the independent iOS badge capability. Each explicit color styles the
presented `UITabBarItem` and clears back to its own native default.
Public fixtures verified the standalone independent strip on iOS 26.4
and 27 and the ordinary paired strip on iOS 26.4. The controller-backed
automatic standalone iPhone strip also styles its matching presented items
on iOS 27 and later. Search, explicit modes, prominence, the sidebar, the
paired modern strip and older hosts without the capability retain their
existing appearance. Spoken badge accessibility and live verification on
earlier runtimes remain open. [Public guide](NAVIGATION_BAR.md)

`IOSNavigationBarOptions.standardAppearance` and `.scrollEdgeAppearance`
are experimental per-bar surface and separator colors for visible bottom
UIKit bars on iOS 18 with independent appearance capability 1. Standard
applies in both compositions. Scroll-edge requires a paired controller's
native edge. Earlier and modern iOS, other placements, Android and hosts
without the capability preserve native paint. The physical iPhone XS
fixture verified live updates, partial nil-edge behavior, and reset.
[Public configuration](NAVIGATION_BAR.md#uikit-standard-and-scroll-edge-colors)

On iPadOS 27 with iOS navigation capability 16, `pinned` and
`sidebarOnly` are experimental placements in either bar composition.
The paired route-first group also supports editing section visibility.
UIKit owns the user's preferences and Reset. Public fixtures exercised
regular selection veto, the compact strip, state retention through
window resize, hidden section routes, and native Back. Earlier host
fallbacks preserve ordinary destinations and section links.
[Public configuration](NAVIGATION_BAR.md)

## Application NavigationBar theme

`ThemeData.navigationBarTheme` is experimental for standalone and paired
NavigationBar. Explicit bar fields precede the nearest local component
theme. A local theme, including an empty value, supersedes the application
component value. Without either declaration the native component defaults
remain in effect. Existing Android capability and UIKit appearance policies
apply. [Application theme decision](adr/0060-navigation-bar-application-theme.md)

The component theme also accepts experimental `NavigationBarBadgeAppearance`
for Android capability 6 and supported UIKit UITabBarItem strips.
`IOSNavigationBarThemeData` supplies standard paint and paired scroll-edge
paint on supported visible iOS 18 bottom bars. A non-null explicit UIKit
bar value replaces the matching theme value. Older hosts keep native or
existing semantic defaults. [Public theme API](NAVIGATION_BAR_THEME.md).


## Phase 15A: Stage 1 theme foundation

Stage 1's approved minimum subset is complete and experimental. The complete
Flutter 3.47.2 / Dart 3.13.2 audit, native mappings, finite matrix and independent
Dart/UIKit/Android evidence are recorded in the
[Stage 1 record](tasks/phase_15a_theme_foundation_preimplementation.md#11-stage-1-implementation-and-acceptance--2026-10-09).
Phase 15 and Stages 2/3 are not complete.

| API / contract | Status | Scope and limits |
| --- | --- | --- |
| `Brightness`, `ThemeMode` | experimental | `dark/light`; `system/light/dark`. Application palette selection follows the pinned selection/fallback semantics; no OS-global appearance override. |
| `ThemeData` | experimental | Required brightness; nullable backgroundColor, accentColor, TextStyle and ColorScheme; TextButtonThemeData and IconButtonThemeData application fallbacks. Equality/hash and copyWith; null copy arguments retain tokens. Fresh replacement removes overrides. Scheme brightness must agree. No complete Flutter Material ThemeData equivalence. |
| `Theme` | experimental | Virtual nearest replacement scope; whole `of` and granular brightness/background/accent/textStyle/component-theme/colorScheme lookups. Existing inherited dependency owner; no native wrapper. |
| `ColorScheme`, `DynamicSchemeVariant` | experimental | All 49 pinned color roles (46 current, three deprecated), brightness, default constructor/fallbacks, fromSeed with all nine variants and contrastLevel, copyWith, equality/hash. 288 independent pinned-source oracle cases. Other helpers retain the classifications in ADR-0054 and its complete API inventory. Value admission is distinct from native automatic consumption. |
| `NativeApp`, `NativeApp.router` theme configuration | experimental | Nullable theme/darkTheme; themeMode defaults to system. Missing darkTheme falls back to theme; missing selected data supplies brightness and null tokens. Theme sits above the existing Navigator. |
| `ThemeData.useSystemColors` | experimental | Defaults to false. In NativeApp, selects the available Android system scheme for the selected theme's brightness. Dart and mapped native consumers share the result. Explicit theme and component tokens retain precedence. iOS, older hosts and unsupported Android devices keep the supplied scheme or native defaults. [Host migration and configuration lifecycle](adr/0054-android-system-color-schemes.md). |
| `MediaQuery` appearance preferences | experimental | platformBrightness, highContrast, disableAnimations fields/copy and Of/maybeOf helpers. Root v3 observations pass through native route-v2 scopes; explicitly constructed data fully overrides. Existing copies/inset transforms preserve provenance. |
| Native default restoration / theme invalidation | experimental | Explicit builders supply existing TextStyle/BoxDecoration properties. Colour-only compatible updates keep metrics/frame/native identity; metric changes use existing measurement/layout. Text colour removal resolves current native defaults; same decoration composition can retain its wrapper when colour becomes null. |

Owner-approved naming correction (2026-10-09): the existing scope/data are now
`Theme` / `ThemeData`; no old-name aliases or Material semantics are added.
Historical Stage 1 evidence retains its original names. The approved first Scaffold
slice is complete and experimental; see the Phase 15B subset below.

Defaults remain native-owned for omitted colour tokens; omitted TextStyle retains
the existing measured 14-point/system-font contract. ADR-0054 extends the historical
lookup-only accent with experimental native configured-button, hosted-item,
AppBar and navigation consumption. Ordinary text/icons, Scaffold and progress
consume declared semantic paint defaults. Shape/spacing/component
properties keep their existing contracts; no global catalogue is introduced.

The [green Chat checkpoint](tasks/framework_theming_2026-11-19/CHAT_GREEN.md)
records actual API24 and iOS26.4 light/dark button/tab observations. It does not
complete the broader theme consumer matrix: editor/search, generic Button,
sheet-surface mapping and full changed-code reload acceptance remain pending.
Explicit component colors still win. UIKit owns glass/prominent contrast and
native menu surfaces; Android uses native Material state lists and tonal tab
indicators. An exact accent is not a promise that every role or control equals
the seed, nor a contrast guarantee for arbitrary explicit colors.

UIKit reports system traits, accessibility contrast and Reduce Motion using the
existing root environment owner. Android reports configuration brightness,
API 34+ contrast and animator availability; API 24–25 motion uses the approved
public setting fallback. Unavailable contrast is false with availability absent;
unavailable brightness has a light compatibility fallback. Availability remains
internal. Scalar text scaling retains the limitations in the environment table.

Flutter Material Theme/ThemeData/ColorScheme/TextTheme/IconTheme catalogues,
automatic/default text inheritance, animated theme interpolation, automatic
button tint, adaptive controls, Material 3 Expressive and Liquid Glass remain
unadmitted by this historical Stage 1 slice. Later experimental component
admission and the in-progress Expressive migration are recorded below; this is
not a current global rejection of Liquid Glass or Expressive. The first Scaffold composition slice is admitted below;
further chrome/insets composition remains Stage 2;
control/catalogue decisions remain Stage 3. Their full per-member admission and
deferral classifications are in the Stage 1 audit; no ignored parameters are exposed.

## Phase 15B: approved first Scaffold slice

The bounded first slice is complete and **experimental**, using the retained Dart
and independent UIKit evidence plus the overall Android public-demo pass in
[Section 14](tasks/phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction).
All Stage 2 and Phase 15 are not complete. The historical API 37 ANR remains
separately unresolved; current native acceptance is simulator/API 36 evidence.

| API / contract | Status | Scope and limits |
| --- | --- | --- |
| `Scaffold` | experimental | Optional stateless finite screen composition. Exact constructor: `key`, nullable `body`, generic `Widget? appBar`, generic `Widget? bottomNavigationBar`, nullable `Widget? floatingActionButton`, nullable `backgroundColor`, nullable `resizeToAvoidBottomInset` (effective true), `bool extendBodyBehindAppBar = false`, `bool extendBody = false`. The nullable entries default to null. Later approved extension slices are specified below. |
| Body / slot media | experimental | A present generic appBar consumes body top padding and a present bottomNavigationBar consumes body bottom padding. Static Scaffold bodies and bare pages fill the allocated slot. Residual insets remain available through MediaQuery for an explicit SafeArea. Direct nonautomatic scrolls add that padding to their content. Managed native insets, explicit body extension, sheets and overlays keep their own policy. Generic bottom children still receive media with only top padding removed. With resize=false and a positive bottom viewInset, the generic bar restores bottom padding from viewPadding. See [ADR-0053](adr/0053-scaffold-navigation-shell.md#residual-safe-area-for-ordinary-page-content). |
| Keyboard / layout | experimental | BottomNavigationBar stays at local [H−D,H], potentially covered by the real keyboard. Unextended body/action content end is max(0,H−max(K,D)), K=local bottom viewInset when effective resize=true, otherwise 0; exclusion occurs once. The 15E body extension is specified below. Focused-field reveal uses existing presentation-space/native scroll owners. Colour-only changes and compatible updates preserve native identity. |
| Background | experimental | Explicit colour, then ambient Theme background token, then no override; no Material scaffoldBackgroundColor/default styling. |

`appBar` intentionally takes `Widget?` rather than Flutter's PreferredSizeWidget.
Neither slot promises a native bar, tab owner or Material component. The complete
Flutter 3.47.2 / Dart 3.13.2 constructor/member classification remains in
[Section 3](tasks/phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit).
ScaffoldState lookup/imperative helpers and drawers are not admitted; native
chrome, general overlays, configurable floating placement and related
individually audited members remain later Stage 2. Stage 3 adaptive controls remain outside this subset.

The owner-approved 2026-10-10 generic-bottom spacing revision passed 72 affected
Dart checks, the pinned Flutter oracle and focused public-runtime comparisons
on iOS Simulator and Android API 36. See [the revision and measurements](tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10).
Original 15B–15D measurements remain historical evidence of their earlier bar
composition. The subsequent owner-approved keyboard-policy correction completes
the current experimental contract with 93 distinct retained deterministic passes,
paired retained iOS evidence, one required Android public root/sheet flow and an
eight-state public Flutter/Natively comparison. See [final acceptance](tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11).
It supersedes above-keyboard bottom-bar placement and the older resize-false bar
media policy. The bar is anchored at local H and may be covered by the IME;
explicit SafeArea remains optional. Proposed iOS
keyboard-following motion is not implemented or admitted; [ADR-0036](adr/0036-ios-keyboard-following-geometry.md)
is Proposed and blocked on native cleanup/route timing, independently of spacing.


## Phase 15C: approved generic floating action slot

The bounded floating slot is complete and **experimental** at its recorded Dart,
iPhone 17 Pro/iOS 26.0 Simulator and Pixel 9 Pro/API 36 emulator evidence level.
See [the approved contract and final acceptance](tasks/phase_15c_floating_action_preimplementation.md#7-implementation-and-final-acceptance).

| API / contract | Status | Scope and limits |
| --- | --- | --- |
| `Scaffold.floatingActionButton` | experimental | Nullable generic `Widget?`, default null. Fixed directional trailing-bottom placement inside the unextended content pocket, 16 logical pixels beyond residual safe padding. Body extension does not move it. Native content uses existing widget/control mappings; no new FAB control or Material styling. |
| Body, media and identity | experimental | The body rectangle and media remain unchanged by the action. Stable virtual branches retain compatible body State/native identity; native leaves place the action above the body without a full-area touch shield. Removing the action retires only its content. |
| Keyboard and motion | experimental | Effective resize true places the action above the represented residual keyboard obstruction; false may leave it obscured. Ordinary layout/property delivery only, no implicit FAB animation. Native keyboard, control and presentation animation ownership remains unchanged. |

No location/animator/Hero/docking API, configurable margin, new aliases, native
chrome or interior-obstruction avoidance is admitted. Callers arrange explicit
spacing for body content that the action would cover. The complete pinned audit
in the task record supersedes only the earlier floating-slot deferral; all other
Scaffold members retain their classifications. Stage 2 and Phase 15 remain
incomplete. The historical API 37 ANR remains unresolved.

## Phase 15D: approved top body extension

The bounded slice is complete and **experimental**, with retained deterministic
and pinned-oracle evidence, independent iPhone 17 Pro/iOS 26.0 acceptance and one
complete Android public-runtime flow on the recovered Pixel 9 Pro/API 36 AVD.
See [the approved contract and final acceptance](tasks/phase_15d_body_extension_preimplementation.md#12-approved-android-test-input-correction-and-final-acceptance--2026-10-10).

| API / contract | Status | Scope and limits |
|---|---|---|
| `Scaffold.extendBodyBehindAppBar` | experimental | `bool`, default false, matching final property. True extends the allocated body to the incoming local top under a present generic appBar. No appBar means no effect. False retains preceding geometry/defaults. |
| Measured body media | experimental | Current measured generic appBar occupied height reaches retained body consumers before body layout/native materialisation, through accepted ADR-0035 and existing owners. Explicit SafeArea and automatic ListView/GridView padding remain distinct consumers. Residual inset arithmetic and appearance provenance are preserved. Without MediaQuery, geometry-only composition does not fabricate media. |
| Native interaction and identity | experimental | Actual bar leaves paint/hit above the body; compatible State, editor/scroll/action native identity and platform touch/focus/IME/navigation ownership remain. Existing root/route viewport and keyboard-hide contracts apply. No second scheduler, environment channel or ABI change. |

The 15D approval admits generic top overlap only. It does not admit native chrome,
Material AppBar/ScaffoldState semantics, banners, overlays, configurable floating
placement or implicit motion. All other pinned constructor/member
classifications remain in the complete 15B–15D audits. Stage 2 and Phase 15 remain
incomplete. Physical-device/all-version validation, recorded nonfatal dismissal
overflow diagnostics and the historical API 37 ANR remain limitations.

## Phase 15E: approved bottom body extension

The bounded bottom-extension slice is **complete and experimental**. Retained
211 distinct affected Dart passes, pinned Flutter fixtures and the complete
iPhone 17 Pro/iOS 26.0 public flow are joined by the unchanged complete Android
public method: **1 test / 0 failures / 28.289 seconds**, all 17 checkpoints on
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, Pixel 9 Pro/API 36,
Google Play 16 KiB arm64 image revision 7. Controls were independently healthy
before Counter; later unrelated Google Photos instability is preserved without
claiming permanent AVD health. See [final evidence](tasks/phase_15e_evidence/README.md).

| API / contract | Status | Scope and limits |
|---|---|---|
| `Scaffold.extendBody` | experimental | `bool`, default false, matching final property. Extends the raw body behind a present generic bottomNavigationBar when effective K<=measured D; suppresses extension for K>D. K is local bottom viewInset when resizing, otherwise zero. False/no bar preserve the existing allocation. |
| Measured body/media and action separation | experimental | Current local finite constraints own H; bar stays [H-D,H], unextended content end E=max(0,H-max(K,D)). Body synthesises bottom padding max(residual padding, admitted D) after existing slot/resize transforms. Both flags compose without double consumption; action uses separate media and unextended E. Explicit SafeArea/automatic ListView/GridView padding and appearance provenance remain. No implicit bottom bar SafeArea. |
| Transaction, native input and identity | experimental | Existing measured slots and accepted ADR-0035 complete retained body dependencies before layout/materialisation and one commit. Real bar/action input, full keyboard/hide, final-editor scrolling, smaller clipped native sheet and restored parent/editor/scroll/bar/action identities pass independently on iOS and Android. No new framework/native ownership or ABI. |

This is the ninth admitted constructor entry. The complete pinned
Flutter 3.47.2 / Dart 3.13.2 [28-entry/member audit](tasks/phase_15e_bottom_body_extension_preimplementation.md#3-pinned-flutter-api-audit-and-semantic-precedent)
supersedes only bottom extension's earlier deferral. Generic application-widget
bars/native typography, stateless optional composition, finite-shortage
diagnostics, fixed generic action placement and existing interior focus/occlusion
limitations remain intentional deviations. No arbitrary floating keyboard
avoidance, full Material endFloat, native chrome, footer/overlay system,
ScaffoldState API or implicit animation is admitted.
ADR-0036 remains Proposed/BLOCKED. Recorded nonfatal shrinking-sheet diagnostics,
physical-device/all-version coverage and historical API 37 ANR remain separate
limitations. Stage 2 and Phase 15 remain incomplete.

## First configured TextButton: approved experimental subset

The owner-approved H1–H3 experimental expansion passes both complete native
public-runtime flows after the approved coupled-removal correction. The
[current implementation record](tasks/stage_2_text_button_implementation.md#current-continuation-coordinated-production-ready-textbutton)
separately records the later appearance, quick-tap and text-scale verification.
The owner-approved native-first H4 implementation adds native rich title/image,
bundled glyph resources and optional whole-control measurement v5. Its public-runtime
acceptance passes on iOS 27 and Android API 37/36 (2026-10-19), after the accepted
ADR-0026 lazy-viewport entry amendment resolved the removal blocker. Arbitrary
Widget layout content and custom composed feedback remain unsupported.
Its 23 executed Flutter reference cases establish reference semantics; the
recorded genuine native flows establish platform behaviour independently.
The [current admitted API inventory](API_FIDELITY.md#approved-expansion-verification-boundary)
distinguishes the verified H1–H3 surface from the approved H4 implementation/gates. Full TextButton production readiness, AppBar
and ADR-0036 remain outside this completion.

### Historical first-slice admission

The subset and evidence counts below describe the original direct-Text slice;
its omissions do not restrict the separately approved and verified H1–H3 scope.

Owner approval accepts ADR-0037 A–F and its narrow UIKit fitting amendment.
[G1–G7 evidence](tasks/stage_2_text_button_evidence/README.md) now admits only
`const TextButton({Key? key, required VoidCallback? onPressed, required Widget child})`
and `bool get enabled => onPressed != null`. The inherited child property stays
`Widget?`; its runtime content must be direct concrete single-line plain Text.
Unsupported content fails before publication. There is no enabled parameter,
string convenience, style facade or icon constructor.

The actual Text child retains Element/key/dependency lifecycle without a physical
label ID, LayoutNode or frame. Existing TextStyle size/weight/style/family, explicit
enabled foreground, direction/alignment and semantics configure one native button.
Native title arrangement, truncation, resources, disabled/press feedback and
accessibility remain authoritative. Native metrics feed Dart-owned final outer
constraints; UIKit's raw preferred fit need not enforce the outer bounds itself.
Synthetic contrast does not create a palette. No implicit Material typography.

[Full pinned audit](API_FIDELITY.md#experimental-textbutton-completion--2026-10-11)
classifies every default/icon constructor entry, inherited public member and all
29 styleFrom arguments. Rich text, native icon/label, stateful terminal projection,
arbitrary child hosting and the remaining button-family APIs require later scoped
admission. Existing generic Button is retained. AppBar stays separately BLOCKED;
ADR-0036 remains Proposed/BLOCKED. This completes neither Stage 2 nor Phase 15.

The historical AppBar stop above is superseded by the owner-approved Stage 3
native-item mapping and Android reorder exception. IconButton's four standalone
profiles, IconButtonTheme and the limited native AppBar implementation are present
but remain under acceptance; no completed surface admission is claimed here.
See the [current checkpoint](tasks/stage_2_native_app_bar_api_preimplementation.md#stage-3-implementation-and-runtime-checkpoint--2026-10-13)
for actual platform results and remaining gates. TextButton H4's Android runtime
blocker and Proposed/BLOCKED ADR-0036 remain separate.

2026-10-21: three review findings were corrected without widening admission:

- IconButton state colours now fall back to the native default;
- AppBar title validation now also applies on compatible updates;
- a wrapped AppBar on iOS now gets the same inset ownership as a direct one.

The iOS acceptance pairs and the Android public flow (Pixel 9 Pro Fold, API 37,
after two harness corrections) pass. Acceptance work the same day fixed
nested-Navigator recreation (`native_control.dart`) and Android night-mode
appearance: Toolbar defaults, then the route background and system bars after a
second review. Gaps remain open and the surface remains under acceptance; see the
[review corrections](tasks/stage_2_native_app_bar_api_preimplementation.md#acceptance-review-corrections--2026-10-21). See the
[2026-10-21 checkpoint](tasks/stage_2_native_app_bar_api_preimplementation.md#review-finding-corrections--2026-10-21)
and the [re-audit](API_FIDELITY.md#review-finding-re-audit--2026-10-21).

The evidence distinguishes 70 affected Dart cases, 18 iOS native unit methods,
20 Android native unit methods, one pinned oracle and one shared runtime flow per
platform. iOS uses a paired hosted observer/XCUI driver; Android passes one test
with zero failures in 12.694 seconds on API 36. No physical-device/all-version
coverage or full Flutter Material rendering equivalence is claimed.

### Adaptive icons (ADR-0038) — experimental, 2026-10-21

| API | Status | Notes |
|---|---|---|
| `Icon.adaptive(material:, sfSymbol:)` | experimental | Natively extension. Renders the Material glyph on Android and a live SF Symbol on iOS, through the `Icon` leaf, `IconButton` and AppBar actions alike. `fontWeight` maps to a declared static font face or `UIImage.SymbolWeight`. Bundled MaterialIcons has only weight 400; other weights fail explicitly before transport. iOS-only symbol weight must be selected separately. |
| `SFSymbol`, `SFSymbols` | experimental | All 9,524 public release-inventory names from Apple SF Symbols 27.0 (140), including public aliases, localized/directional variants and usage-conditioned identities. Each retains its own `introducedIn`; unavailable selections reject explicitly. All previous 6,171 names/versions remain. Apple usage conditions are required independently of technical availability. The [reconciliation](../tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md) separately records 53 legacy-only candidates without published release availability. See the [public contract](../tool/icon_catalogues/README.md) and [accepted ADR amendment](adr/0038-adaptive-native-icons.md#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04). |
| `Icons` catalogue | experimental | All 8,825 pinned Flutter constants, preserving code points and mirror flags, backed by the existing Android font. `Icons.adaptive` remains deferred. |
| Per-icon direction | experimental | `arrowBackward` preserves per-icon fixed selection, verified on iOS 26.4/27.0 in all three containers ([prior evidence](tasks/stage_3_appbar_evidence/directional_symbols_2026-10-23/README.md)). All other names preserve UIKit-owned native direction; Dart direction cannot force a uniform form across images and text attachments. Explicit variants keep native meaning. See [catalogue evidence](tasks/sf_symbols_catalogue_2026-11-04/README.md). Supported iOS releases before iOS 26 and other untested releases retain visual acceptance gaps; they do not exclude public symbols. |
| Font-backed `Icon(IconData)` on iOS | unsupported | Every font-backed icon (`Icons.*`, application or package fonts) fails with an actionable error naming `Icon.adaptive`, in `Icon`, `IconButton` and AppBar actions. This is a recorded Flutter deviation. Natively does not bundle or render icon fonts on iOS. `Icon(null)` stays an empty square; Android is unchanged. |
| `CupertinoIcons` | unsupported | Not admitted; it is an icon font, not system symbols. |

Evidence covers Dart, wire, native unit and hosted iOS/Android AppBar and
IconButton flows on the iPhone 18 Pro Max (iOS 27.0) and the Pixel 9 Pro Fold
emulator. The original catalogue sweep resolved 6,173 native resources on iOS
27.0. The [catalogue-wide verification](tasks/sf_symbols_catalogue_2026-11-04/README.md),
run on 6 November 2026, resolved all 9,524 entries on iOS 27.0 and 9,184 on iOS
26.4, rejecting the 340 newer entries with no unexpected failures. Its 768
representative native comparisons passed against direct UIKit across English/Arabic
launches, retained direction updates and all three image paths. Baseline completeness
is independent of runtime availability; sampling does not establish every symbol's
appearance. No physical-device or older-runtime coverage is
claimed. Availability errors
retain the existing wire rejection status; the detailed symbol/version diagnostic
is emitted in the native app log.

Explicit size is the native symbol configuration's point size, with no guarantee of
square image bounds or identical button dimensions across platforms (approved
deviation). The standalone iOS leaf measures the live symbol's natural bounds
through v6 record kind 2; Dart still applies parent constraints. Restrictive
constraints now fail explicitly when their maxima cannot contain the natural
bounds; choose a smaller explicit point size or allow more space. Empty icons and
Android retain square layout. Native and hosted leaf checks pass at 16, 24 and 48 points;
see [natural-bounds evidence](tasks/stage_3_appbar_evidence/symbol_natural_bounds_2026-10-21/README.md).

Unspecified iOS button-symbol size now uses UIKit's native configuration rather
than inheriting the 24-point leaf default (measurement v7, mapping 5). Explicit
sizes and text scaling remain explicit. Standalone standard, tonal and outlined IconButtons
use native glass on iOS 26+, with filled using prominent glass. Eligible implicit
AppBar controls instead use the contextual fitting documented in the
[native-menu section](#experimental-native-menuanchor--adr-0047-4-november-2026),
including one isolated toolbar background for implicit tonal controls; explicit
factories and geometry retain their requested mapping. Earlier systems
use plain/filled. An outline is applied only when explicitly requested. Android's
Material profiles remain unchanged. Native fitting matches an independent UIKit
control, and real contact captures show native glass feedback; this does not
claim identical SwiftUI and UIKit defaults or verification on older iOS runtimes.
See [button evidence](tasks/stage_3_appbar_evidence/native_button_defaults_2026-10-21/README.md).

### Experimental: IconButton iOS control size

`IconButton`, `.filled`, `.filledTonal`, and `.outlined` accept optional
`ios: IOSIconButtonStyle(controlSize: IOSControlSize.mini/small/medium/large)`
(ADR-0038). The former top-level `iosControlSize` parameter is removed.
UIKit owns the preferred control size; `Icon.adaptive(size: ...)` independently
sets symbol point size. Parent constraints and explicit padding still apply.
Explicit symbol point sizes use medium SF Symbol scale so UIKit glass controls
do not enlarge them through contextual scale resolution. Omitted sizes retain
native defaults. See the [controlled comparison](tasks/stage_3_appbar_evidence/symbol_scale_2026-10-22/README.md).
Omitting the option uses UIKit's default. Android Material sizing and requests
are unchanged. Hosted buttons use configured-control mode for the option. Explicit selection requires
an iOS host supporting measurement v8 / mapping 6; rebuild the native host.

Evidence: focused widget and wire regressions plus independent UIKit fitting
and retained configuration update/reset tests on iOS 27.0. Older runtime
verification remains open; this does not complete Phase 15 acceptance.

### Experimental: IconButton platform style separation

All four IconButton constructors accept `ios: IOSIconButtonStyle`, with
the fields listed below. On iOS, supplying this object selects
native styling instead of `style` and `IconButtonTheme.style`. On Android those
Material sources continue unchanged. Omission preserves shared styling; an empty
object selects native iOS defaults while retaining explicit shared Icon values.
Explicit iOS symbolSize, symbolWeight and foregroundColor override shared
Icon.size, Icon.fontWeight and Icon.color respectively.

Do not combine ios with top-level visual options, including
iconSize, colors, padding, alignment, constraints, visualDensity or enableFeedback:
these combinations throw. Use style for Android, ios for iOS, Icon properties
for shared image configuration and parent widgets for structural constraints.
AppBar leading/actions admit ios: IOSIconButtonStyle through configured-control hosting. Existing constructor native profiles remain.

```dart
IconButton(
  onPressed: save,
  ios: const IOSIconButtonStyle(
    controlSize: IOSControlSize.large,
    symbolSize: 40,
  ),
  style: IconButton.styleFrom(iconSize: 24),
  icon: const Icon.adaptive(
    sfSymbol: SFSymbols.plus,
    material: Icons.add,
  ),
)
```

The admitted fields are:

- `controlSize`, `symbolSize`, `symbolWeight`: independent native control and symbol configuration.
- `appearance`: plain, gray, tinted, filled, borderless, bordered, borderedTinted,
  borderedProminent, glass, prominentGlass, clearGlass, prominentClearGlass.
- `foregroundColor`, `backgroundColor`: UIKit base colors, retaining native state transformations.
- `foregroundStateColors`, `backgroundStateColors`: `IOSButtonStateColors` with
  disabled/highlighted/selected/focused overrides, in that priority order; first
  matching supplied value wins, otherwise the base applies.
- `contentInsets`: finite, nonnegative physical or directional insets.
- `cornerStyle`: fixed, dynamic, small, medium, large, capsule;
  `cornerRadius` requires fixed/dynamic.
- `borderWidth`, `borderColor`: native background stroke; color requires width.

Null symbol size/weight/base-color values retain shared Icon values, then native
defaults. Explicit iOS foreground state colors override the base color even when
Icon.color is supplied; UIKit owns state resolution. Other null fields preserve
factory defaults. Explicit glass appearances use native glass on iOS 26+. Earlier
systems apply the constructor-default fallback instead of rejecting the build:
glass and clearGlass resolve to plain, prominentGlass and prominentClearGlass to
filled. A host that reports no numeric iOS version is still rejected with a host
update instruction. Omitted appearance retains the existing adaptive constructor
profile.
Expanded styles require rebuilding with measurement v9/mapping 7. Android's
Material style, measurements and properties remain unchanged.

```dart
IconButton(
  onPressed: save,
  ios: const IOSIconButtonStyle(
    appearance: IOSIconButtonAppearance.glass,
    controlSize: IOSControlSize.large,
    symbolSize: 25,
    symbolWeight: FontWeight.w600,
    foregroundColor: Color(0xff007aff),
    cornerStyle: IOSButtonCornerStyle.capsule,
  ),
  style: IconButton.styleFrom(iconSize: 24),
  icon: const Icon.adaptive(
    sfSymbol: SFSymbols.plus,
    material: Icons.add,
  ),
)
```

Verification: 845 widget suite tests plus the subsequent 44-test focused suite
(including the new cache-identity test), 292 layout, 102 FFI and 105 public-package
tests passed; analysis clean. Native evidence includes 72 independent UIKit
appearance/corner comparisons, symbol pixels and fitting, native state-update and
reset tests, canonical property validation and v9 wire rejection. Tested on iOS
27.0. Earlier-runtime and full pointer/focus device acceptance remain open.

The [full audit](tasks/ios_icon_button_style_audit.md) records deferred loading,
menus, semantic roles, pointer styling, background outsets/images/shadows and
advanced symbol rendering separately from non-admitted arbitrary native views,
imperative styling callbacks and obsolete effects. This does not complete Phase 15.

Review compatibility correction: weight-only ios works on mapping 6 without
selecting the v9 native-style/background path. Content hosts newer than v10 use
the highest version this client supports, preserving SF Symbol and rich-title
capabilities. iOS font-icon rejection remains actionable using code-point identity;
the generated diagnostic-only Material name map is removed.

Small standalone symbols now use attachment-only line metrics. Paired Dart/native
regression coverage at 8, 12, 14, 16, 24 and 48 points verifies ink containment and
natural-size rendering on iOS 27.0; see the
[review evidence](tasks/stage_3_appbar_evidence/adaptive_icon_review_2026-10-22/README.md).
This is not older-runtime or fresh hosted-flow acceptance.

Platform precedence is intentionally different: Android follows Flutter's child
Icon.size/color precedence over IconButton.styleFrom values. Leave those child
fields unset to inherit the button style. IOSIconButtonStyle is an explicit
Natively platform override and wins over shared Icon values on iOS; with it
present, Material style/theme have no effect on iOS. For Icon.size 20,
styleFrom(iconSize: 30), and ios.symbolSize 50, Android uses 20 and iOS 50.
Without Icon.size, Android uses 30 and iOS still uses 50.

### Native IconButton spacing (23 October 2026)

Row.spacing applies between measured child layout bounds, not visible background
edges. Android retains MaterialButton's native horizontal background insets;
iOS retains UIKit's fitting and glass geometry. In the measured Material 1.13.0
example, spacing 10 yields approximately 18 dp between painted Android circles
because each contributes a 4 dp inset. Flutter with explicit Icon.size 40 instead
has a 10 dp painted gap; Flutter's default-size case has an 18 dp painted gap.
This is an intentional native-rendering difference, not exact Flutter geometry
compatibility. Native dimensions may vary with theme/platform version.

Flutter API verified: existing IconButton and Row spacing semantics; pinned
baseline 3.47.2, relevant button sources unchanged in the 3.47.6 comparison run.
No parameters or surface status changed. Flutter property precedence on Android
does not imply identical painted geometry. See
[ADR-0038](adr/0038-adaptive-native-icons.md#native-button-spacing-clarification--23-october-2026).

### Experimental iOS AppBar action grouping

`AppBar(ios: IOSAppBarStyle(actionGroups: ...))` and
`IconButton(ios: IOSBarItemStyle...)` are experimental Natively extensions.
IconButton.ios uses the shared sealed IOSButtonConfiguration. Use
IOSButtonStyle for body IconButtons and IOSBarItemStyle in either AppBar slot.
The former IconButton-specific configuration/style names remain deprecated aliases. Wrong-context cases
throw with the correct alternative. The old iosStyle and iosBarItem parameters
have been removed without deprecation.

Choose `IOSBarItemStyle.shared(foregroundColor: …)`,
`standalone(foregroundColor: …)`, or `prominent(fill: …, foregroundColor: …)`.
Shared keeps native adjacency. Standalone isolates a plain item. Prominent
owns a native fill and can color its symbol independently. Isolated styles
require singleton declared action groups, validated
on Android too. Groups exhaustively partition unique action keys in reading order.
Null groups restore automatic adjacency. Clearing style restores the plain item
without replacing its identity. All configurations have value equality; group
order matters and null differs from an empty list.

For an image-only item, explicit bar foreground takes precedence over Icon.color
and resolved shared icon/foreground colors. Otherwise UIKit supplies contrast.
On iOS, a qualifying colour-only local IconButton.styleFrom background requests
native prominence when the caller omits IOSBarItemStyle. An explicit plain bar
style leaves shared background colour to Android. An image-only prominent
glyph override on iOS 26+ requires host capability 2.
Text and image-and-text buttons in either slot map prominent(fill:) to a
content-only configured UIButton inside a prominent UIBarButtonItem. The item
receives the fill and UIKit supplies the toolbar background and native press
interaction. Omitted fill uses the native default. Explicit foreground precedence
and separate symbol/text colors remain supported; absent foreground uses the
observed white prominent contrast. Prominent items occupy singleton native groups.
Both missing content-color fields are resolved explicitly, so an unstyled symbol
does not independently inherit light/dark bar tint. Live appearance transitions,
override clearing and native pressed states in both slots are verified on
iOS 26.4 and 27.0 in the
[foreground follow-up](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/prominent-foreground-followup.md).
Hosted non-attributed titles and images retain their resolved foreground inputs
during sheet presentation; state overrides and clearing use the same native
resolver. UIKit still owns dimming/compositing: inherited tint and explicit fill,
or explicitly colored symbol and label, may receive different visible treatment.
This is verified on iOS 26.4 and 27.0 in the
[presentation follow-up](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/presentation-dimming-followup.md);
exact composited color parity is not promised.
Clearing prominence restores ordinary adaptive toolbar foreground/background on
the retained item and control. Explicit IOSButtonStyle glass/prominentGlass
requests instead retain their configured native button factory, suppressing the
outer bar background for all resolved glass factories (glass, clearGlass,
prominentGlass and prominentClearGlass) on admitted configured text-bearing
controls. Each background-owning item is isolated in a native
singleton group so UIKit honors hidesSharedBackground. Decorative avatar
content remains independent; content-only plain and semantic filled toolbar
buttons retain their bar-owned surface. See the
[menu/background correction](tasks/app_bar_native_menu_2026-11-03/implementation/ios-background-2026-11-04/README.md).
On iOS either AppBar slot always projects an `IconButton` as a system
UIBarButtonItem with no custom view. UIKit supplies the shape, hit area and
feedback. `IOSBarItemStyle` selects the explicit variant. Without it,
`IconButton.filled` requests native prominence and a shared background can
also request prominence. Tonal selects native isolation where allowed.
Glyph styling and current enabled, selected and app-controlled states map
to the retained item. Shared border, geometry and overlay are Android/body
control inputs. The iOS AppBar accepts an Icon terminal, including through
non-layout wrappers. AppBar button capability 3 admits callback-controlled
MenuAnchor and passive composed artwork for that trigger. Explicit focus,
onHover and onLongPress on a system item have actionable diagnostics. [ADR-0038 correction](adr/0038-adaptive-native-icons.md#owner-correction--native-ios-appbar-iconbutton-identity-2026-11-29)
Android ignores ios rendering configuration, preserving Material
system-menu properties and shared glyph tint. Configured hosting separately admits the existing Material button profiles as action views.

Before iOS 26 UIKit bar items have no shared or prominent backgrounds, so the bar
styles fall back instead of rejecting the build: standalone() has no effect (the
item keeps its glyph tint), and prominent uses the foreground as glyph tint,
falling back to the fill. A hosted text-bearing control keeps its own appearance.
Explicit glass appearances use the fallback above. Explicit groups
(`IOSAppBarStyle.actionGroups`) still require iOS 26 and are rejected earlier,
naming the setting and device version. The numeric ABI v10 OS fields select these
before transport; missing fields require a host update, and localized strings are
never parsed. shared() alone requests no new availability feature. Execution on
an iOS 18 device after these fallbacks is pending; see the
[search follow-up evidence](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-followup-2026-11-01/README.md).

```dart
AppBar(
  title: const Text('Documents'),
  ios: const IOSAppBarStyle(actionGroups: [
    IOSBarActionGroup([ValueKey('add')]),
    IOSBarActionGroup([ValueKey('edit'), ValueKey('share')]),
  ]),
  actions: [
    IconButton(
      key: const ValueKey('add'),
      ios: const IOSBarItemStyle.standalone(),
      icon: const Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus),
      tooltip: 'Add', onPressed: add,
    ),
    IconButton(
      key: const ValueKey('edit'),
      icon: const Icon.adaptive(material: Icons.edit, sfSymbol: SFSymbols.pencil),
      tooltip: 'Edit', onPressed: edit,
    ),
    IconButton(
      key: const ValueKey('share'),
      icon: const Icon.adaptive(material: Icons.share, sfSymbol: SFSymbols.squareAndArrowUp),
      tooltip: 'Share', onPressed: share,
    ),
  ],
)
```

UIKit owns background shapes, spacing, placement, accessibility and feedback;
there is no numeric-gap promise, custom action view or Dart separator node.
Tests cover wrapper keys, clearing without replacement, invalid partitions,
Android mutation equivalence and native atomic rejection. Independent UIKit
comparison on iOS 27 verifies matching symbol frames in LTR/RTL with retained
items. iOS 26 and pre-26 runtime execution remain unverified; older OS requests
are guarded and rejected, not approximated. No phase-completion claim follows.


### Experimental native AppBar in iOS sheets — 23 October 2026

An AppBar inside a sheet route owns that sheet's UINavigationItem through a
stable sheet UINavigationController (ADR-0037's approved sheet amendment).
UIKit owns medium/large detents, drag dismissal, bar layout and aggregate safe
areas. Chrome changes do not recreate the sheet or alter the presenting page's
bar. Existing native acknowledgement and scoped retirement release both the
sheet container and its route. Full-screen modal AppBars remain unsupported.

Recovery of a failed sheet replacement is verified on iOS 27.0 only
([ADR-0040](adr/0040-sheet-navigation-containment-and-recovery.md)). On iOS
16–26, recovery liveness (observed restoration or fault, never an indefinitely
pending transaction) is an untested, owner-accepted exception.

Managed chrome occupies no additional Dart slot. The existing primary-scroll
adjustment contract remains; non-scrolling content uses explicit SafeArea when
it should avoid chrome. No synthetic bar-height inset is added. Android, public
constructor signatures and the wire protocol are unchanged.

Scene-hosted regressions cover chrome ownership, detent geometry, hide/show,
programmatic/native-callback dismissal, release and failed-preparation rollback.
An iOS 27 real-touch driver verifies detent expansion, cancelled drag, swipe and
button dismissal, repeated presentation and explicit SafeArea body placement.
Older iOS runtime execution remains unverified. Surface status remains
experimental; this does not complete Phase 15.

### Experimental AppBar leading — ADR-0041, 23 October 2026

`AppBar.leading` admits one existing Button, TextButton or IconButton through the same component
wrappers and shared two-mode hosting as actions. It has a separate retained slot; `actionGroups` partitions
trailing actions only. Existing `IOSBarItemStyle` gates and colour restrictions
apply; leading is a singleton. Moving a key between slots does not retain identity.

`automaticallyImplyLeading` defaults true. With no explicit leading, UIKit supplies
system back and Android supplies themed up for a page with a predecessor in its
nearest stack. Roots, standalone sheets and nested roots do not infer an outer
stack's back item. Explicit leading runs its supplied callback, not an implicit
pop. False hides implied back. Non-null `leadingWidth` throws: native bars own
geometry, insets and RTL placement. Drawer/CloseButton inference remains deferred.

On iOS 27.0 and 26.4, custom leading replacing back and hidden back both prevent
edge/content swipe-back. Natively preserves this UIKit behavior without a fallback.
Removing custom leading restores system back and swipes. Android system and
predictive back remain native-owned; up enters the existing guarded Dart pop path.
Future pop-veto admission must route up through the same veto as system/predictive
back. No pop veto is admitted today. These are explicit Flutter deviations, not
full rendering or pop-policy compatibility.

Validation: [per-runtime and Fold evidence](tasks/stage_3_appbar_evidence/leading_swipes_2026-10-23/README.md).
Phase 15 remains in progress.


### Experimental AppBar title sizes — ADR-0042

`AppBar.titleSize` admits `AppBarTitleSize.standard` (default), `.medium`, `.large`.
UIKit geometry remains unchanged. iOS medium/large share one UIKit large-title appearance
and collapse natively on scroll.

Android medium/large (ADR-0042 stage 2, experimental): when a `Scaffold`'s `appBar`
is an `AppBar` with a medium/large title, the bar collapses natively with the
body's primary vertical scroll view, as Material 3 `exitUntilCollapsed`. MDC owns
the bar's height and the body's vertical position; Dart lays the body out at the
Scaffold area (below the top safe area, above the keyboard) minus the native-measured
pinned action row. The host reports loudly if MDC ever allocates a different body
height. These compositions throw on Android until verified: `bottomNavigationBar`,
`floatingActionButton`, `extendBodyBehindAppBar`, and presentation in a sheet. An
AppBar outside a Scaffold uses static, non-collapsing content-only intrinsic
fitting through ADR-0012. In an IndexedStack branch Scaffold, a large AppBar
in the top slot also collapses when reached through component-only wrappers.
Structural wrappers and hosts without pinned-row measurement capability 2 keep
static fitting for wrapped bars. Standard AppBars also use this
path unless an explicit standard toolbarHeight is supplied. Android AppBar
capability 2 / NATM-NATR v12 supplies all three defaults and the collapsing
pinned-row reservation; legacy capability 1 supplies only static medium/large. Dart applies the parent constraints and allocates the body;
system insets remain outside the metric. Insufficient height fails explicitly,
as does an older host lacking that capability. Public `leadingWidth` remains
unsupported. Switching between standard and medium/large rebuilds the bar's
native views; medium↔large keeps them.

On Android, a complete ColorScheme supplies `surfaceContainer` for the
collapsing AppBar's native content scrim. The native scrolled-under transition
and separate Search surfaces remain in place. Omitting the scheme restores the
MDC scrim, and explicit title colors retain precedence.
[Android AppBar paint contract](adr/0054-android-collapsing-appbar-paint.md).

The retained AppBar palette also applies when Android replaces the native
collapse host during a configuration change.

`IOSAppBarStyle.largeTitleDisplayMode` admits `.always` for expanded modes.
`AndroidAppBarStyle(collapsingSize: AndroidCollapsingSize.medium/large)` optionally
confirms the selected size; the admitted Scaffold envelope supplies collapse, while static use does not.
Both styles have value equality. Valid foreign-platform tuning is a documented
no-op, but contradictory sizes, non-null tuning with standard, and explicit
`toolbarHeight` with medium/large throw on every platform. Existing title, leading,
action-group and prominence rules remain. Explicit title styling applies to both
iOS appearances. Android title fitting/rendering preserves unspecified native
typography fields even when other fields are explicit; fresh independent partial-font
checks cover Android. Existing iOS title behavior is unchanged.

`AndroidAppBarStyle.startPadding` and `endPadding` are experimental dp
overrides for the compact row of every AppBar size. Each null side keeps the
current Material style, and an explicit zero removes padding on that side.
Direction, native margins, content insets, touch targets and expanded-title
placement keep their native behavior. This has no effect on iOS or older
Android hosts. [Padding and host support](adr/0042-android-appbar-padding.md).

A direct standard Android `Scaffold.appBar` without Search paints the full
slot including safe-area edges on hosts with edge-surface capability 1.
The row keeps its Material spacing and safe control bounds. Native defaults,
semantic colors and explicit opacity apply to the outer surface.
`extendBodyBehindAppBar` continues to control body underlap.
[Measured stock comparison and render checks](tasks/freshline_android_appbar_surface_2026-11-28.md).

On iOS, and on Android in collapsing mode, an expanded route admits a
non-scrolling body or one vertical primary scroll owner. Competing or nested-horizontal primary scroll compositions throw.
Owner decision (2026-10-23): a nested scroll first created in a lazy window is
rejected on its own first layout, before successful publication. An iOS route
can therefore fail when that item scrolls into view, rather than at initial
build. Builder content is not statically prevalidated.
Automatic is omitted; inline is deferred. No
Flutter SliverAppBar equivalence is claimed. UIKit keeps geometry, scrolling,
back gestures and sheet detents/dismissal; Natively does not replay scroll state.

[Acceptance evidence](tasks/stage_3_appbar_evidence/large_titles_stage1_2026-10-23/README.md);
[Android stage-2 evidence](tasks/stage_3_appbar_evidence/android_collapse_stage2_2026-10-24/README.md);
[native default-sizing acceptance](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-default-sizing.md).
The historical iOS evidence covers 26.4/27.0 suites and touch flows, larger text,
effective RTL, fresh non-scrolling layout, groups/prominence and sheets. The fresh
Android checkpoint covers independent default sizing and Fold static/title/collapsing
flows, including light/dark static bars; it is not a fresh iOS validation claim.
Integration/direction on supported iOS releases before iOS 26 remain unverified.
Phase 15 is not complete.


### Internal status-bar visible preparation (ADR-0043)

Experimental: iOS hosts with optional lazy-range preparation capability v1 can
synchronously prepare the currently visible lazy rows during UIKit's status-bar
scroll-to-top interaction only, including behind translucent AppBar chrome.
Complete means committed and acknowledged; busy/failure/scope refusal keeps the
existing asynchronous status-top exception. Ordinary cache retention, touch
prepared-window protection and UIKit offset ownership are unchanged. No new public
widget parameter is exposed. Normal and reversed real-touch simulator selections
and both native suites pass on iOS 26.4 and 27.0; video screening reports no missing
row bands in those runs. Release performance, actual mid-animation touch overlap
and older runtimes remain unverified. Android and general synchronous touch
preparation are not admitted by this change. See the
[implementation evidence](tasks/stage_3_appbar_evidence/status_top_sync_2026-10-24/README.md).

### Experimental: configured buttons in AppBar.leading and actions

Both slots admit the existing Button, TextButton, TextButton.icon, IconButton,
IconButton.filled, IconButton.filledTonal and IconButton.outlined constructors.
Their admitted styles, rich text/image-plus-label compositions, component wrappers,
callbacks, enabled state and native focus/interaction paths are reused. This is a
shared configuration contract, not a permanent constructor whitelist. Arbitrary
toolbar widgets, missing button families and a new overflow subsystem are not admitted.

Default representable IconButtons remain system items. Other admitted configurations
use configured UIButton customView on iOS and a fitted native Button/MaterialButton
as actionView (actions) or a native sibling before Toolbar (rich leading) on
Android. A host exposing hosted button capability v1 is required; missing/unknown capability throws before transport.
UIKit/Android AppBar chrome own outer placement; native buttons own internal
layout and feedback.
Dart retains composition, constraints and keyed item identity. Buttons have no Dart
frames inside the bar. Explicit min/max/fixed requests constrain native fitting;
this does not guarantee an oversized control fits every toolbar or that every label
remains untruncated. Android actions use native IF_ROOM overflow, finite fitted
action dimensions and existing native insets. Natural-size leading is constrained
by the native sibling row through WRAP_CONTENT; explicit sizes retain native
fitting. No aggregate width allocator or custom overflow system is introduced.

Android's configured leading retains its actual button before the retained
Toolbar in logical LTR/RTL order (ADR-0041, 2026-11-02 amendment). Compatible
icon/up controls retain Toolbar's navigation slot. Medium/large bars pin the
native row; compact centring uses the remaining Toolbar area. Toolbar-specific
start insets and search-child animation do not extend to the sibling. This does
not itself admit avatars or arbitrary widgets; the later ADR-0045 section below
admits its restricted experimental compositions. See the
[focused implementation and visual evidence](tasks/stage_3_appbar_evidence/android_leading_2026-11-02/implementation-followup.md).
Android overflow labels resolve current native Expressive menu defaults on initial
construction and retained light/dark updates. Visible configured-button styles
remain effective; the semantic overflow representation uses native menu appearance.
The existing collapsing-container theme rebuild can dismiss an open popup; reopening
resolves current defaults. See the [focused native comparison and contrast evidence](tasks/stage_3_appbar_evidence/android_leading_2026-11-02/overflow-followup.md).

UIKit owns visibility/overflow. Explicit native group menu representations stay
synchronized with current semantic label/image, enabled/selected state and primary
callback. One activation invokes that callback once. Overflow uses native menu
appearance: custom backgrounds, composed visual layout, long press, hover, focus
and pressed-state interactions are not preserved in the menu. Visible controls
retain supported interactions. Natively allocates no combined widths or capacity
policy. Existing iOS group-key partitions count all action types. IOSBarItemStyle
normally selects system hosting; its approved prominent(fill:) case also admits
text-bearing configured controls in leading and actions. Other system-only cases
still reject incompatible control settings. Shared
IOSButtonConfiguration/IOSButtonStyle/IOSButtonAppearance are experimental across
the existing button variants; deprecated IOSIconButtonConfiguration/Style/Appearance
typedefs preserve callers. Explicit iOS configuration isolates shared geometry,
background and interaction styling. Under owner-approved ADR-0038 C1, shared/local
and component-theme `textStyle`, `foregroundColor` and `iconColor` still supply
content styling. Child Text style fields and Icon.color override shared content;
explicit iOS foregroundColor overrides both symbol and text/run colors.
Omit that field to request separate icon and label colors. Clearing each override
resolves the next source; clearing all restores inherited/native defaults. Null
fields retain applicable content/native defaults. A literal background on glass
or clearGlass is rejected; use a verified fill factory such as prominentGlass or
filled instead.

ADR-0038 C2 admits standalone local `minimumSize`, `fixedSize`, `maximumSize`,
`padding` and `tapTargetSize` with `IOSButtonStyle`. Visible sizing resolves
independently of the interaction target; padded targets remain at least 48 where
parent constraints allow. Explicit iOS contentInsets take precedence over shared
padding. Component-theme geometry remains isolated by explicit iOS styling.
Omitting/clearing local geometry restores native fitting. Ordinary AppBar hosting
keeps its existing geometry contract. See
[native control sizing](tasks/native_control_sizing_2026-11-07/README.md).

The ordinary-button correction and focused evidence are recorded in
[the 5 November report](tasks/ordinary_button_styling_2026-11-05/README.md).
This changes no menu-row styling contract or ordinary null-callback disabling.

Acceptance was reopened after the mixed-button review. Custom-control groups now
keep system prominent and non-sharing items isolated, preserving their requested
appearance; removing the last custom control clears the semantic menu groups.
Both iOS 26.4 and 27.0 pass the focused mixed-action input and native regressions.
The hosted unstyled TextButton.icon now uses a plain native configuration and
adaptive UIColor.label for both symbol and text, including while pressed. Real
input verifies default, explicit foreground and clearing on iOS 26.4/27.0; native
feedback and standalone TextButton defaults remain intact. Shared styles and
representative leading/actions transitions pass on both runtimes. Native IF_ROOM
plus constrained leading fixes the crowded Android overlap/wrong-target failure;
a 320 dp LTR/RTL real-input check verifies distinct and current callbacks and a
disabled overflow entry. Android overflow is enabled only when the visible
control is enabled and a current primary callback is registered. Callback-only
updates refresh that state. A visible long-press-only control remains enabled;
its overflow entry is disabled because a menu cannot invoke long press. Android
overflow has the same native-menu visual and secondary-interaction limitations
listed above.

These are focused corrections, not owner visual acceptance or universal capacity
guarantees. Live refresh/removal of already-open menu metadata and complete
narrow/large-text glyph/hit containment remain open. See the
[shared-style and press follow-up](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md);
[earlier reacceptance findings](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/reacceptance.md)
remain historical evidence. The subsequent [prominent/primary-callback follow-up](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/two-button-followup.md)
records the scoped expansion and its runtime results.

Leading hosts one control, separately from ordered trailing groups. Explicit leading
runs its supplied callback and takes precedence over automatic back/up. Removing it
restores the existing implication policy. No cross-slot identity guarantee is added.
Validation and concrete limits: [implementation evidence](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/implementation.md).
Phase 15 remains open.


#### Hosted IconButton variant follow-up — 2026-10-26

All four existing IconButton constructors admit shared, standalone and prominent
IOSBarItemStyle in leading and actions. Constructor appearance is the default;
explicit iOS appearance overrides it on iOS. Compatible system items and configured
content use their existing paths; Android retains its Material constructor profile.
Native suites and focused real-input acceptance pass on iOS 26.4/27.0 and the Fold.
Unrelated row batches retain toolbar group/menu identity; event/state updates remain
synchronized. This does not establish final owner visual acceptance.

Historical deep-return recordings reproduced transient blank body intervals on
**both** iOS runtimes with mixed and system-only bars. Those scope-refused requests
were subsequently traced to unnecessary ancestor layout invalidation and corrected
by the constraint-sized lazy viewport relayout boundary. The existing synchronous
preparation scope and asynchronous fallback are unchanged. See the
[original observations](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/icon-variants-scroll-return-followup.md)
and [later correction and validation](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/status-return-layout-boundary.md).
The owner additionally verified successful scroll-to-top on their physical iPhone
in profile mode; this is owner interaction testing, not instrumented release
performance evidence or a claim that blank frames can never occur.

#### Independent public button widgets — 2026-10-26

IconButton and TextButton independently extend NativeControl and retain their
experimental supported configuration and seven-constructor hosting inventory.
Owner-approved compatibility change: an IconButton is no longer assignable to a
TextButton variable. Constructor signatures and usable public members remain;
IconButton.child is its actual selected icon, with no synthetic Text label.
Generic Button and both public widgets share the existing internal configured
element, native configuration/fitting and event paths. No ABI, native rendering,
layout ownership, navigation or scrolling change.

Separately, explicit AppBar action groups apply the accepted singleton rule to
every effective isolated semantic bar style, including prominent TextButton,
TextButton.icon and Button. Validation is platform-independent; Android's emitted
menu configuration is unchanged. A configured IOSButtonStyle prominent-glass
appearance alone does not impose this semantic bar-item grouping restriction.
See [focused validation and retained limits](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/public-button-separation.md).
This refactor adds no visual acceptance or Phase 15 completion claim.


### Material 3 Expressive foundation — migration in progress, 26 October 2026

The Android construction/fitting and maintained project source now use MDC 1.14.0
and `Theme.Material3Expressive.DayNight.NoActionBar`; generated projects copy
those same sources. TextButton and all four IconButton variants select official
Expressive component style attributes. This supersedes the old dependency/theme
statements above; historical measured Material 1.13 geometry is evidence for that
version only. It does not establish current Expressive visual acceptance.

Owner-approved compatibility narrowing: explicit Android `ButtonStyle.shape`
(including styleFrom, copyWith/merge and component themes) is **unsupported** and
throws before transport. Native variants/styles/context retain shape ownership.
`side`, foreground/background/state colors and supported size controls remain.
iOS shape support is unchanged. Existing applications using an explicit rounded
or stadium Android button shape must remove it or scope it to iOS. The framework's
text-button demonstration was its only non-test button-shape caller; the owner's
example is unchanged.

Same-mounted native press evidence verifies shape motion after supported updates;
this is not complete foundation acceptance. Static Expressive AppBar intrinsic
fitting and separate collapsing acceptance pass on the API 37 Fold emulator,
including a generated project. The finite-fling expectation was corrected against
an independent native reference; no production scrolling change was required.
A subsequent [default-palette follow-up](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/dark-mode-contrast.md)
corrected the acceptance fixture's forced light local Theme, with independent MDC
state-color comparisons, retained system-theme updates and measured enabled contrast
(6.12:1 light / 10.91:1 dark text). Generated Android parity passes the same bounded
checks, including text scale 2.0. No production theme workaround was necessary.
Bounded mixed-toolbar flows with Reduce Transparency and Reduce Motion enabled
separately also pass on iOS 26.4 and 27.0; this is not complete accessibility acceptance.
The [native-default button typography correction](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-typography.md)
is implemented under accepted ADR-0037: independent Android capability 1 / v13
preserve unspecified fields; explicit supported typography and clearing use the
current native theme on retained controls. Independent native comparisons and
bounded live standalone/leading/action updates pass on the API 37 Fold emulator.
[Collapsing-title animation](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-title-transition.md)
also follows the themed MDC default; the framework-imposed SCALE override is removed.
[Native-default hosted icon metrics](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-icon-metrics.md)
also retain unspecified size and icon-label spacing through independently
negotiated capability 1 / v14, including nested AppBar fitting and mounted updates.
MDC supplies defaults; explicit icon sizes retain child-before-style precedence
and documented scaling; clearing resolves current defaults on retained controls.
Standalone Icon and iOS are unchanged. Independent native metrics/fitting and a
fresh generated Android standalone/leading/action flow pass on API 37; this is
bounded icon-metric acceptance, not complete accessibility/animation coverage.
Final platform appearance/accessibility coverage,
older Android versions and the public generic `Button` decision remain open. See the
[migration report](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md)
for exact tests and limits. Phase 15 remains open.


### Experimental AppBar subtitle/alignment — 27 October 2026

- `AppBar.centerTitle` is **experimental** (owner-approved 3 November 2026).
  Nullable `bool?`, default null: preserve native compact defaults. On Android,
  `android.titleAlignment` wins; otherwise true requests native center and false
  logical start. Clearing the shared value reveals a remaining Android override;
  clearing both restores native defaults on the retained bar and title root.
  Compact native subtitles follow the resolved value. Composed standard titles
  use existing native root placement, without changing descendant layout.
  Expanded alignment remains independent. Android centers within the retained
  Toolbar, excluding configured leading siblings; fitting can shift/narrow
  composed content, and integrated search can leave no visible heading space.
  No Flutter theme/action-count heuristic or compensating offset is applied.
  Owner-approved amendment (7 November 2026): on iOS 16+, false selects UIKit's
  public browser-style leading title region, keeping title/titleView separate from
  native Back. True/null restore navigator placement; native fitting and transitions
  remain authoritative, with no forced geometric centering or large-title centering.
  Descendant text alignment is unchanged. Explicit false requires AppBar-content
  capability 3; older hosts retain true/null behavior. Clearing preserves item/title
  identity. Runtime evidence currently covers iOS 27; older supported-runtime
  visual acceptance remains open. Actual iOS 27 interactive cancellation and
  completion are now recorded in Chat. See the
  [title-placement implementation](tasks/app_bar_title_placement_2026-11-07/README.md).
  Android precedence and existing search/subtitle/composition restrictions remain.
  See the [complete API audit and scoped validation](tasks/app_bar_center_title_2026-11-03/implementation.md).
- `IOSAppBarStyle.backIndicatorText` is **experimental**, an owner-approved
  Natively iOS extension (7 November 2026). Nullable String, default null: decorate
  the existing native Back indicator independently of the previous route's actual
  history title. Empty text gives arrow-only; null clears/restores owned appearance
  and predecessor display mode. UIKit owns touch fitting, feedback, navigation,
  history and accessibility; it announces Back, not the decorative count. Existing
  indicator artwork/native preferred symbol dimensions are preserved. No Back is
  added on a root route; Android ignores the property. Requires AppBar-content
  capability 4 (iOS 16+); prior hosts reject nonnull use clearly. Runtime acceptance
  covers iOS 27 retained updates/clearing, native-size comparison, light/dark, RTL,
  larger text and actual Back cancellation/completion/history. The minimum UIKit
  arrow size at smaller text settings was checked on iOS 26.4 and 27.0 and
  confirmed on an iPhone XS on iOS 18.7.11, including touch and history. VoiceOver
  spoke “Back button” on iOS 27.0 and physical iOS 27.2.1. Earlier iOS runtimes
  remain open. [Framework contract](tasks/app_bar_title_placement_2026-11-07/BACK_INDICATOR_IMPLEMENTATION.md) ·
  [Chat hardware and spoken evidence](tasks/chat_example_2026-11-07/BACK_INDICATOR_VALIDATION.md).
- `AppBar.subtitle`: optional plain Text, including the existing admitted component
  wrappers. Supported partial style: font family, size, weight, style and color;
  direction is retained. Ordinary Text defaults are not injected. Rich/interactive
  labels, Text alignment/semantics overrides, forced newlines and exact line-count
  requests are not admitted. Native controls own automatic wrapping/truncation.
- Android uses native Toolbar/CTL subtitles. iOS 26+ uses separate native compact
  and expanded attributed subtitle defaults. On supported iOS releases before iOS 26 **content and styling
  are intentionally not displayed**: no prompt, titleView, concatenation or geometry
  change. Query `ConfiguredButtonMeasurementContext.supportsAppBarSubtitle` to adapt.
  Independent host projection capability 1 is required; OS support alone is not
  transport support. Actual older-runtime execution remains unverified.
- Known native limitation accepted by the owner on 2026-10-27: in the tested
  iOS 26.4 light-mode, colored/block-backdrop navigation configuration, title and
  subtitle can become white/pale against white during push/interactive pop. An
  independent UIKit reference also reproduces without subtitles; matched 27.0
  frames remain readable. This is not a claim about all iOS 26 releases. Native
  defaults remain; no hard-edge workaround is applied. See the
  [exact configuration, transition evidence and limits](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-navigation-remedy-followup.md).
- `AndroidAppBarStyle.titleAlignment` and `expandedTitleAlignment` admit nullable
  `AndroidAppBarTitleAlignment.start/center`. Omission/clearing restores native
  defaults. Both fields have an explicit documented no-op on iOS. No public
  `leadingWidth` admission or height-policy change.
- Android content-only intrinsic fitting uses capability 3/NATM-NATR v15. The
  existing cache and synchronous intrinsic-query contract remain; no new scheduler.
- Fresh evidence: affected Dart/native suites; independent Android fitting and
  five-mode rendered/input checks; iOS 26.4/27.0 actual subtitle/style/removal/RTL,
  compact/expanded/standard scroll and same-mounted light/dark/light input flows.
  Live large-text, generated-project and comprehensive accessibility coverage are
  not inferred from these results. Adaptive search is implemented experimentally;
  its complete acceptance and Phase 15 remain open.

See [the six-area matrix](reports/joint_appbar_capability_audit_2026-10-27.md) and
[subtitle evidence](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment.md).


### Experimental adaptive-search results composition and lifetime — 29 October 2026

Exactly one of `AppBarSearch.results` or `resultsBuilder(context, query)` is required
and validated in all build modes before feature effects. Existing direct calls remain
valid; the public `results` field is now nullable. The builder receives text-only
query updates in presentation-local MediaQuery/Directionality. Compatible type/key
updates preserve State; selection/composition-only changes do not deliver new query
configuration. Programmatic query changes do not synthesize onChanged.

By default, results remain mounted through native dismissal and unmount after
confirmed completion through normal framework reconciliation. State.dispose runs once;
results-owned listeners can be removed there. Reopening mounts fresh results
State/native descendants, retaining the native search control and measured root.
Cancelled dismissal preserves results. `retainResultsOnClose: true` keeps results
State hidden and pauses framework query delivery; reopening delivers the latest
query, even at unchanged bounds. Other rebuilds use the last delivered query.
Application streams, timers and asynchronous work are not automatically paused.
Enabling retention while hidden does not mount/revive results; disabling it releases
retained results. Authorized cleanup is irreversible. Owner removal disposes results
under either policy. onActiveChanged is not disposal completion.
Application controllers, external caches/data and arbitrary asynchronous work are
not automatically disposed or cleared. Existing platform query-clearing behavior
is unchanged. A lazy list's itemCount does not imply that many mounted native rows.

Search, results-lifecycle and hidden release-publication capabilities must each be
1; incompatible transport is distinct from OS availability. Fresh Android and iOS
26.4/27.0 targeted application checks pass. Subsequent bounded owner-assisted
VoiceOver checks pass on iPhone 14 Pro Max / iOS 27.2 for disposal and retention;
targeted matched native theme/motion comparisons also pass. Legacy-iOS execution
remains blocked by runtime/toolchain setup, and live Dev requires the absent
production transport implementation. Complete acceptance remains open. The confirmed
ordinary-Column defect is corrected and verified; the historical unexplained rejection
remains a separate observation. See the
[current evidence and exact prerequisites](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md).

Fresh query/retention validation and remaining limitations: [implementation matrix](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/query-retention-implementation.md). No new capability or wire version was added for these Dart-only composition policies.

### Experimental application AppBar theme — ADR-0063

`ThemeData.appBarTheme` provides `AppBarThemeData` to descendant bars.
The nearest `AppBarTheme` can replace the application component theme.
Optional defaults include compact placement, standard Android height,
Android logical row padding and expanded title placement. Android intrinsic
capability 7 adds standard native title spacing and trailing action menu
padding. These fields resolve independently and participate in native fitting.
A bar can override each admitted field. Scoped `iconTheme` and
`actionsIconTheme` affect projected native glyph size and color.
`toolbarTextStyle` provides native font and color defaults for hosted plain
labels. Explicit item styles win.

`AppBar` and `AppBarThemeData` also admit native background, foreground,
shadow and plain title/subtitle styles on capable hosts. On modern UIKit,
leave the expanded native scroll-edge background in place so the drawn
title stays visible. Android uses its existing expanded/compact surfaces
and content scrim. Android outline shadow color requires API 28+ and
existing native outline elevation. Old hosts retain their previous paint.
Android paint capability 2 admits experimental `elevation` on `AppBar`
and `AppBarThemeData` for a standard static bar. The explicit bar value
overrides the theme, including zero. Clearing restores stock elevation.
UIKit, earlier hosts, expanded/scroll-linked bars, Search and custom
leading hosts retain their native elevation.
Android paint capability 3 admits experimental `scrolledUnderElevation`
for medium and large ordinary AppBars with one visible primary vertical
scroll view. The existing Material envelope owns lift, animation and
resting elevation. Clearing or removing the target restores the native
style. Standard bars, Search, UIKit and earlier hosts keep their defaults.
`statusBarIconBrightness` is an experimental foreground preference for
one full-window ordinary page Navigator with a participating generated
root, on Android API 30+. A retained update follows the active
page. Clear restores the current native default. UIKit, older roots, nested and
paired navigation, Search and modal presentations keep their native
contrast. System backgrounds and lower-bar icons remain window-owned.
See the [guide and runnable example](APP_BAR_THEME.md) and
[readiness record](tasks/appbar_phase15_readiness.md).

### AppBar search placement — experimental, 30 October 2026

`AppBarSearch.placement` defaults to `AppBarSearchPlacement.automatic`, preserving
UIKit automatic placement and Android's separately measured search-entry row.
Explicit `AppBarSearchPlacement.appBar` is an experimental Natively extension:

- Android MDC 1.14.0 uses its Expressive AppBarWithSearch assembly overlay, a direct
  Toolbar SearchBar, native leading/IF_ROOM actions and contained SearchView.
  Native compact title/subtitle space may be zero; use automatic for the existing
  separate row. Integrated medium/large subtitle-only bars are not admitted;
  standard subtitle-only and medium/large title-only or combined headings remain
  admitted. Content is forwarded without replacement by a search hint.
- iOS 26+ requests UIKit integrated search placement and disables bottom-toolbar
  integration for that explicit choice. UIKit chooses inline field versus search
  button. Supported iOS releases before iOS 26 request the native stacked fallback;
  execution on those older runtimes remains owner-deferred. Clearing restores automatic placement and
  toolbar integration. No fixed entry position/width is promised.

Explicit appBar intent requires independent `appBarSearchPlacement: 1`; protocol
incompatibility fails before effects and is distinct from OS API availability.
Android intrinsic fitting uses NATM/NATR v17 kind 3 for nondefault placement, with
existing v14 nested buttons; automatic-only requests keep their older format.
Placement is part of measurement/cache identity. Retained active updates reuse
search controls/results and do not force close/reopen. Query styling/clearing,
resultsBuilder, optional retention, default disposal, callbacks, ABI 8 and
navigation ownership retain their accepted contracts.

See [accepted mapping and API examples](adr/0044-adaptive-native-appbar-search.md#accepted-amendment--explicit-app-bar-search-placement-2026-10-30)
and [implementation, fresh checks and native comparison evidence](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/implementation/README.md).
This experimental surface does not close broader search or Phase 15 acceptance.

### AppBar search entry — experimental, 31 October 2026

`AppBarSearch.entry` defaults to `AppBarSearchEntry.adaptive`, preserving the
existing placement behavior. This is a Natively extension, not a Flutter API.
`icon` supplies a native search affordance; `field` selects a separate native row
with automatic placement and Android's integrated toolbar field with appBar
placement; `none` supplies
no built-in entry and permits an application trigger calling `controller.open()`.
An unequal entry replaces the Search child while retaining the AppBar, route
and branch. A reused controller keeps its query and selection. The new editor
starts closed with a fresh results lifetime. This also applies to hot reload.
With the same entry, placement, controller, callbacks and supported styling
keep their existing retained update contracts.
[Entry replacement](adr/0044-appbar-search-entry-replacement.md).

Android uses the MDC 1.14.0 Expressive connected SearchBar/contained SearchView for
adaptive/field, and a native IF_ROOM search item or application trigger with the
same standalone contained SearchView for icon/none. UIKit icon uses managed
integratedButton on 26+, with an ordinary item/direct presentation below 26.
UIKit field defaults to a pinned managed row for both placements.
Set `AppBarSearch.hidesSearchBarWhenScrolling: true` to let UIKit collapse and
reveal the field while scrolling. The option updates on the existing editor.
Earlier host binaries keep the field pinned. Android and other entry types
retain their existing behavior. For placement history, the former appBar+field
title-view entry was retired on 2026-11-01 (ADR-0044 amendment), so appBar+field
does not guarantee inline placement on iOS and admits titles and subtitles.
None directly presents the retained UISearchController without installing a
managed search entry. Active editor placement remains UIKit-owned. Other heading
rules and the existing Android flexible subtitle-only exclusion remain unchanged.

Nondefault entry requires independent host `appBarSearchEntry: 1` and the existing
search/results/cleanup prerequisites; explicit appBar also requires placement 1.
Android intrinsic requests use NATM/NATR v18 with unchanged v14 nested-button
requirements. Adaptive retains earlier version selection. Host incompatibility is
separate from OS fallback. Older-runtime execution remains explicitly deferred.

Focused validation on 2026-10-31 covered all eight entry/placement pairs on each
platform (its iOS appBar+field results describe the retired mapping),
iOS 26.4/27.0 and targeted iPad 27 input, including a visible software keyboard and
mandatory native Search submission. Direct associations preserve exact cleanup and
navigation handoff authority. Matched larger-text checks additionally correct
query-font resolution to each native editor's local traits, preserving UIKit's
category bounds and explicit overrides. Fresh matched native-owner TalkBack
checks cover icon, custom-trigger and inline-field traversal, disabled discovery,
activation, focused-result removal and usable focus return/reopening. Standalone
icon/none also passed platform Back/edge cancellation. These do not replace
full-Dart accessibility acceptance or new-entry physical VoiceOver execution.
The additional iOS 27 matched-toolbar keyboard attempt remains failed and
classified separately from the passing all-entry software-keyboard executions.

Android Search uses the owning AppBar's complete ColorScheme for the native
idle, lifted and open surfaces, query and hint text, and back and clear icons.
An explicit query color takes precedence in the editor. An omitted or
accent-only palette uses the current native control defaults. Same-brightness
palette updates retain the native editor and its editing value.
[Android search paint contract](adr/0054-android-appbar-search-paint.md).

Broader search/Phase 15 acceptance remains open. See [implementation evidence](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md).

### Experimental AppBar subtree composition — 3 November 2026

Scoped owner approval of [ADR-0045](adr/0045-native-subtree-hosting-for-appbar-composition.md)
admits passive native-backed leading and standard compact titles, plus passive
`IconButton.icon`/`selectedIcon` content inside the existing native button in
leading/actions. No public Avatar/CircleAvatar or host widget is added.
Image/initials leading, actionable avatars and Row/avatar/name/status titles use
existing primitives, constraints, State and native descendants. Native controls
retain placement, input and background feedback. On iOS and Android, a branch
Scaffold in an `IndexedStack` can retain these passive AppBar slots when
initially hidden and across selection changes. AppBar actions are available
when that branch is active. Composed foreground keeps its
existing native title/image fade limitation. Descendants retain explicit
Text and decoration styling. With subtree capability 3, passive Icon leaves
inside an existing configured IconButton inherit size and tint independently
from the button's admitted style, theme and native defaults. An explicit value
on the Icon takes precedence for that field. Subtree capability 2 retains the
explicit Icon size and color contract. The inheritance is experimental and the
fresh application checks cover Android API 37 and iOS 26.4. [ADR-0045 amendment](adr/0045-native-subtree-hosting-for-appbar-composition.md#accepted-bounded-amendment--composed-iconbutton-inheritance-18-november-2026)

`IconButton.supportsComposedIconDefaults(context)` is an experimental Natively
extension. It reads the nearest active native host and returns true only for
negotiated subtree capability 3. Detached and inactive contexts, missing
snapshots and unrecognized capabilities return false. It does not subscribe
and does not imply that a particular placement, composition or menu is supported.
The iOS AppBar accepts a single Icon or, with MenuAnchor and AppBar button
capability 3, passive composition supplied as the retained item's image. The
body and Android AppBar retain their bounded composed IconButton paths.

Actionable content requires a nonempty tooltip and one primary action. Enabled,
selected and current callback semantics use existing button/semantic native overflow
paths. Nested controls/events, onLongPress, external subtitle with composed title and custom
expanded/collapsing title combinations are not admitted by this slice. Standard
custom titles replace the ordinary title/subtitle. Ordinary native expanded titles
with leading/action avatars retain their existing mapping. Long/large text is
bounded and clipped. Ellipsis remains unadmitted; the later Text.maxLines amendment
is documented separately and does not expand AppBar allocation. Matched UIKit
56×36 toolbar buttons preserve32×32 composed content through their native image
allocation; nominal insets are not subtracted again. Genuinely smaller parent
bounds still constrain/clip content. No arbitrary large-title animation.

Independent host capability 1 is mandatory; incompatible hosts reject requested
composition while ordinary projected bars keep working. Android fitting uses
intrinsic capability 4 / v19. Existing native facilities define an iOS 16+ / Android 24+
path without dropping actions. Fresh execution covers Android API24 and36,
iOS26.4 application input and iOS27.0 native tests, with separate pinned Flutter
and UIKit/MDC references. Execution on supported iOS releases before iOS 26
remains unverified.

The [implementation/evidence report](tasks/app_bar_avatar_2026-11-03/README.md)
records native root/control retention across actual VM hot reload and release on
restart on both platforms, TalkBack traversal/activation/disabled/focus restoration,
and already-open native overflow. Android refreshes visible rows; UIKit More
snapshots rows until dismissal/reopen. Current guards prevent stale disabled/removed
activation. Decorative initials use existing empty Text.semanticsLabel; clearing
restores native text accessibility. Full VoiceOver and execution on supported iOS
releases before iOS 26 remain open. No executable Live Dev consumer exists; production FFI/shared protocol are
verified. The experimental slice is not fully accepted for commit. Broad AppBar
composition and Phase15 remain open.

The [logo/status/count client](tasks/app_bar_composition_2026-11-03/README.md)
adds runnable ordinary-widget examples and focused acceptance coverage through
the same experimental hosting: passive logo leading, logo/name compact title,
inside-bounds directional status-dot avatars, native-button icon/count actions
and text/status/count compact titles. No public widget or capability is added.
Existing hosted preferred-measurement invalidation and button projection readiness
are corrected for compatible content removal and inherited scale/direction updates.
Count9/10/100/removal/restoration, retained identity/current callbacks, native
overflow/search, supported styling/clearing and settled badge containment pass
fresh iOS26.4 and AndroidAPI36 application checks. Older Android execution, VM
lifecycle, image races, protocol rejection and native fitting references are
reused from the avatar evidence, not fresh execution of every new composition.

The owner explicitly confirmed ADR-0045's transient allocation-to-Dart-refit
clipping boundary; frame pairs disclose that interval. Persistent settled badge
clipping is a failure. Finite compact title text can still wrap/clip at narrow
widths or large text; no new ellipsis, font shrinking or automatic status omission
is admitted. The ordinary UIKit collapsed-title finding was a fixture defect:
an outer SafeArea constrained the primary scroll viewport. Equivalent direct
UIKit reproduces it; the corrected fixture keeps that viewport under native
chrome and places SafeArea inside the scroll, using the existing managed-primary
mapping. Corrected expanded/collapsed pixels and real input are recorded in the
[review](tasks/app_bar_composition_2026-11-03/review.md). AX presence/model label
alpha alone do not establish painted visibility. Broad composition,
the inherited accessibility/runtime/Dev gaps and Phase15 remain open.

### Experimental circular progress and passive AppBar status — 3 November 2026

[ADR-0046](adr/0046-native-circular-progress-and-passive-appbar-actions.md)'s approved
implementation candidate exports `CircularProgressIndicator` with key, value,
backgroundColor, color, strokeWidth, semanticsLabel, semanticsValue, constraints,
trackGap, padding, androidVariant and iosStyle. Android uses native MDC1.14
Material3 Expressive flat/wavy circular progress, determinate/indeterminate;
iOS uses actual UIKit medium/large activity. Valid numeric input on iOS displays
indeterminate activity, with no visual percentage. Valid backgroundColor,
strokeWidth, trackGap and androidVariant are intentional iOS no-ops; iosStyle is
an Android no-op. Both selectors are independent Natively-specific extensions.
NaN/infinity, invalid geometry, malformed records and incompatible hosts still
fail before effects. Circular capability2 is required only for an active selector;
default calls retain mapping1/v20, active selectors use approved mapping2/v22.
The [public property table and shared-code example](CIRCULAR_PROGRESS.md) and Dart
API tooltips define every parameter, clearing and availability. Explicit accessible
values describe application status; UIKit never fabricates a percentage.
Omission retains native defaults; clearing restores current themed defaults on the
retained control. Native appearance, size, animation and AX tree are intentional
Flutter deviations. Padding wraps constraints; parent bounds remain authoritative.
The [complete repeated API audit](tasks/native_circular_progress_2026-11-03/api-audit.md)
classifies every pinned3.47.2 constructor parameter/property. Linear progress,
adaptive constructor, Flutter painter options/controllers and public progress-theme
APIs are not part of this implementation.

Existing experimental AppBar subtree paths accept passive progress in leading,
compact title and action content. Passive actions require a meaningful nonempty
semantic summary; native disabled overflow status has no callback. Android refreshes
open rows, while UIKit snapshots until dismissal/reopen. Independent progress and
passive-action capabilities plus applicable existing hosting/fitting capabilities
are mandatory. No new public AppBar parameter or special AppBar spinner exists.

Fresh wire/cache/pre-effect tests, pinned oracle, independent native fitting,
actual application input, theme transitions, TalkBack, and actual VM reload/restart
results for the base slice are retained in the [base acceptance report](tasks/native_circular_progress_2026-11-03/README.md).
Fresh affected variant/compatibility checks, inspected captures and precise reused
versus fresh accounting are in the [options report](tasks/native_circular_progress_options_2026-11-03/README.md).
Side-by-side native references and application visuals were inspected. Large compact
title text/spinner content can exceed its native allocation and clip; no arbitrary
geometry conceals that limitation. ADR-0045's accepted transient refit boundary is
unchanged. Full physical VoiceOver, older supported-runtime execution, and transient
animation/refit-frame observations across search/overflow/navigation are still
open. This is **experimental with incomplete acceptance**, not fully accepted
progress support or Phase15 completion.
The [identity correction](tasks/native_circular_progress_identity_2026-11-03/README.md)
retains the native leaf across nullable padding/constraint updates; its initial
UIKit transient animation observation is qualified there.

### Experimental native MenuAnchor — ADR-0047, 4 November 2026

Owner-approved D1–D4 is implemented as a **bounded experimental API with incomplete
runtime acceptance**, not complete Phase15 admission. Ordinary IconButton (all
variants), TextButton/TextButton.icon and Button have no nativeMenu input, including
internal Dart button configuration. Null onPressed retains disabled behavior.
MenuAnchor owns MenuItemButton/CheckboxMenuButton and bounded recursive
SubmenuButton declarations and association. Owner-approved E1–E4 extends eligible
AppBar anchors to mounted body IconButton, TextButton/TextButton.icon and existing
constrained Button content. The ordinary callback explicitly requests
MenuController.open(). Body live IconButton content requires finite parent
max-width and max-height: use existing ConstrainedBox/SizedBox composition. Native
fitting supplies intrinsic whole-control size; Dart retains outer-frame ownership.
An iOS AppBar MenuAnchor can use TextButton, TextButton.icon or a
system IconButton with AppBar button capability 3 or 4. Capability 4 on iOS
17.4+ uses the item's native menu, including UIKit overflow and submenus.
iOS 16–17.3 uses the existing flat action sheet anchored to the system
item. Older hosts retain their negotiated mappings.
Experimental `MenuAnchor.toolbar` is a Natively extension for leading and
actions. Its required builder chooses the button, including native styles,
and receives the nullable activation callback. Activation uses UIKit's item menu or the
admitted Android/earlier iOS activation path. It does not expose a controller or
root lifecycle callbacks. iOS admits icon-only and plain title-only triggers.
Android also admits the configured label variants and label-plus-icon forms.
See the [toolbar usage and availability](NATIVE_MENUS.md#declare-a-toolbar-menu).
The [extension audit](tasks/app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/api-audit.md)
classifies every SubmenuButton member and style helper.
[Runnable body/AppBar example](tasks/app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/examples/body-and-appbar-menus.dart.txt)
uses live passive avatar content, checked/disabled rows and two submenu levels.

The exact admitted constructor subset, every omitted pinned-baseline member's
classification and intentional native timing deviations are in the
[complete surface table](tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-surface.md).
[Compiled icon/avatar examples](tasks/app_bar_native_menu_2026-11-03/proposed-api.md)
show whole-trigger and row disabling. Native components own menus. Android uses
Compose Material3 1.5.0-beta02 Expressive from existing Views; automatic overflow
stays AppCompat and can look different. UIKit >=17.4 uses the retained UIButton.
On iOS26+, eligible implicit default/semantic-filled/filled-tonal AppBar icon and live-avatar content
uses contextual toolbar fitting; an association adds no standalone glass factory.
Implicit tonal controls receive one isolated toolbar background in leading and
actions. Explicit sharing and requested action groups win; parent-only group/slot
updates retain and reconfigure the same controls.
Explicit native appearances/geometry retain their configured fitting and the
existing glass-background suppression/singleton grouping. Clearing restores the
contextual native defaults. [Matched fitting evidence](tasks/app_bar_native_menu_2026-11-03/implementation/content-only-fitting-2026-11-04/README.md)
includes26.4/27.0 application and independent UIKit comparisons.
Android24+ and iOS17.4+ retain the full admitted menu subset. The owner-approved
8 November amendment additionally maps flat unstyled MenuItemButton text actions
on iOS16–17.3 to native action sheets with distinct capability6. Disabled and
destructive roles are supported; checks/icons/submenus/nonnull styles/element
sizes reject rather than lose semantics. This branch is implemented but actual
older-runtime execution is unverified. Natively's OS floor remains iOS16.
Experimental `MenuAnchor.isSupported(context)` is a Natively-only, read-only query
sharing declaration validation: known2–5 on Android/iOS17.4+, matched6 only on
iOS16–17.3. Missing/unconfigured roots and unknown capabilities return false.
True guarantees only flat unstyled base availability; stricter declarations and
trigger-hosting requirements remain independent. See the [query contract](tasks/native_menu_capability_query_2026-11-08/README.md)
and [bounded native fallback](tasks/native_menu_capability_query_2026-11-08/FALLBACK_DECISION.md).
Unavailable declarations follow the existing unsupported-
request validation policy; there is no admitted silent no-op or older visible-
trigger wrapper. Automatic AppBar overflow remains unchanged; on admitted UIKit
runtimes, an application menu requested from More retains its separately approved
wrapper/extra activation. F1 remains rejected. See the [public menu contract and
complete fallback example](NATIVE_MENUS.md).
Public element-size styling (D5) is not admitted.

isOpen/onOpen/onClose observe native presentation asynchronously; a request is
not an observation. Approved R1 allows a fresh explicit open on the same retained
visible UIKit17.4+ button after its matching dismissal starts. UIKit decides
acceptance; nothing is queued or replayed. An accepted replacement keeps observed
activity continuous and ignores older configuration completions. Approved R2 also
lets a fresh request on another current visible button reach UIKit when every
earlier modern button presentation is dismissing. Each controller closes only at
its own matching completion; exit/entry observations may overlap. An interactive
menu still blocks another owner. With AppBar button capability 4, UIKit
opens and dismisses the system item's menu. A nonnull trigger callback
enables the item without being invoked. Action callbacks still run. The
controller reports false for `isOpen`, emits no root lifecycle callbacks, and
throws `UnsupportedError` on attached `open()` or `close()`.
[Rapid/tonal correction evidence](tasks/app_bar_native_menu_2026-11-03/implementation/rapid-tonal-2026-11-04/README.md)
records the bounded implementation and remaining runtime/input gaps.
[Rapid-reopening evidence](tasks/app_bar_native_menu_2026-11-03/implementation/rapid-reopen-2026-11-04/README.md)
includes matching native transitions and authorized XS18.7.11 release input. Open snapshots may remain visually unchanged while current
callbacks, row membership and enabled-state checks reject stale actions. Omitted
or cleared explicit icon tint restores native defaults. Full MenuStyle/Flutter row styling,
arbitrary rows/groups, position, persistent/tristate menus, custom menu
focus policy and Flutter overlay ownership are not admitted. SubmenuButton admits
only key, supported leadingIcon, recursive menuChildren and a nonempty plain Text
child. Empty children disable their branch; nonempty all-disabled branches remain
accessible. Native components own branch affordances and child navigation.
closeChildren is the approved attached-only no-op for flat declarations; it throws
UnsupportedError for hierarchical anchors, because native child-only control has
no admitted mapping. close dismisses the complete native presentation. Root
isOpen/onOpen/onClose report root activity, never child-navigation state.
Body/hierarchy requires menu capability3/4/5; body composed hosting requires subtree
capability 2 or 3 and NATM/NATR23. Flat AppBar capability2 remains compatible. Unknown capabilities
reject the request rather than flatten hierarchy or silently drop actions.

[Implementation evidence and limitations](tasks/app_bar_native_menu_2026-11-03/implementation/README.md)
separate fresh application input from reused independent probes. The owner-approved
[5 November availability amendment](adr/0047-appbar-application-native-menus.md#accepted-initial-availability-amendment--5-november-2026)
replaces older-iOS execution as an initial-scope gate; it does not claim16–17.3
menu support. Native lifecycle, Android TalkBack/keyboard and iOS reload/restart
evidence are updated in the linked continuation below. Manual UIKit keyboard and VoiceOver acceptance is now owner-confirmed on
5 November; detailed historical logs are not expanded by that confirmation. Phase15 remains open.

[5 November remaining-acceptance evidence](tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/README.md)
updates that earlier evidence boundary without broadening admission. The Android
presenter anchors to the visible control frame in window coordinates; internal
text/content scrolling does not move the anchor. Native positioning and edge
avoidance remain authoritative. Actual retained-source movement follows the
source on Android; UIKit can retain the original source preview while open,
as independently reproduced with an ordinary-layout UIKit reference. Reopening
uses the current source. Open row updates can remain snapshots on Android while
UIKit can update in place; current membership/enabled/callback validation applies
in either case. Fresh TalkBack traversal, activation and focus restoration are
recorded with restored settings; speech was not assessed.
[Fresh eligible cross-page input](tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md)
now verifies five AppBar/body icon/live-avatar overlap sequences in both navigation
directions: old dismissal completion cannot alter the newer controller. Matched
Android input verifies Down, Space/Enter, submenu Enter/Back, root Escape and
trigger focus restoration. Right/Left alone do not enter/return in the tested
official native component; Enter/Back are verified alternatives. UIKit key results
match independent controls under the same simulator conditions; XCTest does not
deliver Return/Escape as the expected HID keys. No universal UIKit keyboard
limitation is inferred. The owner subsequently confirmed satisfactory manual UIKit keyboard and
VoiceOver behavior; no per-case logs are inferred. Older-runtime execution
remains unverified and outside the accepted initial menu availability. N1 remains pending; Phase15
remains open.

#### Approved MenuItemButton styling — 5 November 2026

ADR-0047 S1–S3 admits experimental `MenuItemButton.style: ButtonStyle?`, requiring
known menu capability4/5 and matched Dart/native hosts. This supersedes the earlier
menu ButtonStyle exclusion only for the exact bounded mapping. Android projects
foreground/background/icon color, typography, content padding and icon size;
UIKit projects image tint only. Remaining valid shared fields are documented
contextual no-ops. Omitted/cleared inputs restore native defaults; only enabled or
disabled callback state resolves. Open snapshots stay native; current callbacks,
disabled checks and retained identity remain authoritative. Checkbox/Submenu styles
and styleFrom are not added. [Complete supported mapping, no-ops and runnable example](NATIVE_MENUS.md#menuitembutton-styling--approved-experimental-subset).
Owner-confirmed satisfactory manual UIKit keyboard/VoiceOver behavior supersedes
historical outstanding classifications without inventing per-case evidence.
Actual iOS16–17.3 menus remain unverified/unavailable in the accepted initial scope.
N1 remains pending/unimplemented; Phase15 remains open.

#### Approved destructive menu actions — 6 November 2026

ADR-0047 DSTR1–DSTR3 admits experimental `MenuItemButton.destructive`, a
**Natively-specific** boolean defaulting to false, not a Flutter parameter.
True requires known menu capability5 and matched Dart/native hosts. Current
Android hosts and UIKit17.4+ advertise5; UIKit16–17.3 remains unavailable (zero).
Existing descriptor2/3/4 menus retain their behavior. UIKit adds the public
UIAction destructive attribute; Android Expressive projects enabled label/icon
fallback to the current Material error token, without claiming a Compose role.
Explicit admitted image/foreground styles keep their precedence. Disabled rows
stay disabled and retain native colors unless an existing explicit state-resolved
projection applies. UIKit title colors remain platform-owned. False/clearing
restores ordinary appearance on reopening; native open snapshots remain allowed.
Root and submenu command leaves are admitted, not checked rows or branches.
[Exact mapping, precedence and example](NATIVE_MENUS.md#explicit-destructive-commands--natively-extension).
[Approval, fresh comparisons and limitations](tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/README.md).
No new presenter, lifecycle or C ABI shape. N1 remains pending; Phase15 stays open.

## Reusable static Image composition (7 November 2026)

Owner-approved ADR-0048 admits experimental `Image`, `Image.asset`,
`Image.network`, `ImageFrameBuilder` and `ImageErrorWidgetBuilder`. Exact managed
AssetImage keys (package=null; null scale→1) and HTTP/HTTPS NetworkImage reuse
native loaders/caches. Provider scale divides oriented pixel dimensions. Pure
Dart ImageLayoutNode handles parent constraints, intrinsic aspect sizing and
finite nonnegative explicit width/height. Native views own all seven BoxFit modes,
alignment, RTL mirroring, image semantics and sampling. fit=null uses contain;
alignment=center, matchTextDirection=false and excludeFromSemantics=false.

frameBuilder receives null while pending, then 0/false for the first static
image. It may omit, wrap or return the pixels child without stopping acquisition.
errorBuilder replaces failure and precedes frameBuilder; it receives a sanitized
Exception and null stack. Without it, failure uses the Dart zone error policy and
the blank default child. Image dimensions/semantics apply to the supplied pixels
child, not arbitrary replacement widgets. Equal providers retain the request;
changed sources clear prior content and reject stale completion. Native source
and optional pixels views are retained through compatible updates/reassembly.

Ordinary clipping/initials and IconButton composition work in existing passive
body and live AppBar hosts. Native buttons retain callback/disabled/feedback and
accessibility ownership. Optional image host capability 1 is required; missing or
unknown capability rejects before image mutations. ABI v8 and NATM/NATR v23 are
unchanged. Existing iOS16+/Android24+ floors remain; Android API28+ uses ImageDecoder
and API24–27 uses BitmapFactory plus platform ExifInterface orientation.

Pinned Flutter oracle, Dart sizing/widget/FFI regressions, native iOS tests,
Android native-graphics tests, actual iOS application integration and both example builds pass within the bounded
[implementation report](tasks/reusable_image_composition_2026-11-07/README.md).
Fresh Android application input/AX, spoken VoiceOver/TalkBack, older runtime
execution, additional narrow-width/orientation coverage, changed-code VM reload
and post-restart callback acceptance remain gaps. Actual iOS no-change hot reload
and restart smoke checks completed with inspected display captures. Experimental
admission does not claim those checks passed or complete Phase 15.

File/memory, density variants/package/bundle, animation, byte progress/loadingBuilder,
headers, cache dimensions, color/opacity, tiling/nine-slice and gaplessPlayback are
deferred. Flutter sampler/isAntiAlias parity, custom ImageStream providers and web
HTML strategy are not admitted. The [complete API audit](tasks/reusable_image_composition_2026-11-07/api-audit.md)
classifies every pinned constructor parameter/property. No omitted parameter is
accepted and ignored.

### Experimental native sheet configuration — 19 November 2026

`NavigationPresentation.sheet(ios: ..., android: ...)` is shared by NativeRoute,
NavigationPage and NativePageRoute. The [native sheet guide](NATIVE_SHEETS.md)
is the complete option, unit, availability, migration and exclusion contract.
Omitted/empty options preserve native defaults; `.sheet` call sites migrate to
`.sheet()`. Options are immutable for one retained logical route. Equal rebuilds
retain identity; changed options fail before native work. UIKit/Material owns
live resizing, keyboard behavior, accessibility actions and dismissal.

For an iOS sheet whose root content is a Scaffold, its resolved background
color paints the existing native sheet controller across its full surface,
including native stretching. Theme and local color updates retain the
controllers. A nested Scaffold paints its own region. Removing the root
Scaffold restores the captured UIKit backing. Alpha is composited once.
Android keeps the Scaffold decoration used by its existing Material sheet
shape-fill bridge. Existing sheet options have no explicit background-color
field. UIKit interaction is verified on iOS 27.0 Simulator; older-runtime
interaction remains unverified.

IOSSheetOptions/IOSSheetDetent and AndroidSheetOptions/AndroidSheetState are
experimental. iOS 15 maps custom detents to native large; iOS 16+ admits native
fixed/fraction detents; page sizing uses the native iOS 15–16 presentation-style
fallback and iOS 17+ property. Android uses pinned Material Components 1.14.0
native behavior, including an optional accessible native drag handle. See the
[scoped validation report](tasks/native_sheet_options_2026-11-19.md) for actual
runtime evidence and explicit older-runtime/screen-reader limitations.

Configured routes require matching updated native hosts (configured prepare
opcode 8 and settled-event version 3). Legacy unconfigured wire encoding remains
unchanged. Live option updates/controllers are deferred; nonmodal/persistent
sheets and Flutter-rendered bottom-sheet semantics are not admitted.

The [19 November release-check matrix](NATIVE_SHEETS.md#release-check-support-matrix-19-november-2026)
now includes a passing actual-runtime Android API 24 public interaction test.
Physical iPhone evidence is limited to signed Release installation/launch; hosted
and UI interaction checks did not complete before device access was withdrawn.
iOS 15/16 execution and actual audible VoiceOver/TalkBack focus-flow acceptance
remain open. Sheet configuration remains experimental.

AndroidSheetOptions.stops, initialStop and AndroidSheetStop are experimental.
Material projects up to three positions, with content usable alone or
followed by full. IOSSheetOptions uses detents and initialDetent independently.
IOSSheetDetent.content is experimental and uses a custom detent on iOS 16+
or native large on iOS 15. A sole content detent on a capable iOS host fits
the outer Scaffold and its AppBar and body. A body without an automatic
content scroll uses the residual UIKit top inset once by default. UIKit
retains automatic primary scroll insets. Each platform retains its default
and configured behavior when its new option is omitted. Navigator exposes
capability queries for older hosts. The [native sheet guide](NATIVE_SHEETS.md#declare-platform-resting-positions)
covers constraints, fallbacks and platform examples. Live updates remain
deferred, and arbitrary extra Android positions are outside the current API.

### Router diagnostics — 19 November 2026

`Router(debugLogDiagnostics: false)` is an **experimental Natively extension**.
Opt in with `true` to print a declaration-order route-template tree, presentation
kinds, default template, optional names, scoped mount messages, resolution/redirect
summaries and committed-location observations to stdout/IDE Debug Console.
It is assertion-gated: normal profile/release builds are quiet. Disabled routers
perform no diagnostic formatting. No builder or guard runs for route discovery.
Route-first shell routers inherit enabled diagnostics from their enclosing Router
when mounted, with explicit shell-branch scope; ordinary nested routers opt in
independently and ordinary IndexedStack children are never inferred to be routes.
Locations use templates, omitting parameter/query values and result payloads.
Existing framework error reporting is unchanged; diagnostic failure summaries do
not repeat exception messages/stacks. See [usage, output and evidence](tasks/router_diagnostics_2026-11-19/README.md).

### Router-wide guard

`Router(guard: ...)` is an **experimental Natively extension** using the
existing `RouteGuard` type. It receives the matched leaf's `NativeRouteState`
and runs before that candidate's route guards, including after redirects.
The existing error, redirect and refresh rules apply to the default location,
configured links and path/name operations. An omitted guard preserves the
existing route-only behavior and synchronous unguarded path. Direct imperative
routes and native Back or dismissal do not perform location resolution.
[Accepted decision](adr/0031-router-policy-and-redirect-continuation.md#router-wide-guard-amendment)

### Builderless native routes

`NativeRoute` can omit `builder` when it supplies `guard` and keeps the
default `presentation`. This experimental API can alias a URL or group child
routes without contributing a page on iOS or Android. The guard receives the
full resolved candidate URI and can return null for a matched child. A terminal
builderless match requires a redirect and reports `missingRedirect` if policy
supplies none. Route diagnostics display builderless declarations as `redirect`.
[Accepted decision](adr/0031-router-policy-and-redirect-continuation.md#builderless-route-declarations)


### iOS component theme overrides (experimental)

The `ios` field on `ButtonThemeData`, `TextButtonThemeData`,
`FilledButtonThemeData`, `OutlinedButtonThemeData`, `ElevatedButtonThemeData`
and `IconButtonThemeData` accepts the existing `IOSButtonStyle`. Set each on
its corresponding `ThemeData` component. Widget overrides take precedence for
the fields they supply. UIKit uses the same appearance availability and native
control states as for a widget-local style. AppBar items use the separate
`AppBarThemeData.iosBarItemStyle` and existing bar-item style contract.
`IOSNavigationBarThemeData.selectedItemColor` sets the selected native tab
tint on the bar. These iOS-specific fields have no effect on Android.

### Platform-specific button styles (experimental)

TextButton, FilledButton (including tonal), OutlinedButton, ElevatedButton,
IconButton and their component themes accept `android: ButtonStyle(...)` and
their existing `ios:` configuration. Local platform fields override the
component's platform fields. Supplying an active branch at either level excludes
legacy `style:` at both levels on that platform. If neither level specifies
the active branch, the deprecated shared style keeps its legacy behavior.
An omitted iOS contentInsets preserves the UIKit controlSize preset. An Android
branch uses the existing admitted Material styles, including their shape rules.

On standalone configured buttons, `IOSButtonStyle.visualSize` requests the
visible size in logical points. `minimumTapTargetSize` sets a floor on the
native button frame around that centered surface. Both are optional finite,
nonnegative `Size` values. Parent constraints still apply. Each value can be
set on the button or inherited independently from its iOS component theme.
UIKit retains control of hosted bar item geometry.

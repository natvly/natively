# API Fidelity

## AspectRatio, FractionallySizedBox and Wrap

The [box layout audit](tasks/remaining_public_apis_2026-12-02/README.md) records
every parameter, alignment enum value, and deliberate boundary against
Flutter 3.47.2 / Dart 3.13.2. The published Flutter oracle outputs cover
constraint priority, directional offsets, overflow and conditional clipping.
Only ordinary mounted box layout and the existing native rectangular clip
are admitted. Flutter render-object extension points and hit testing outside
native bounds do not form part of this structural layout contract.

## Divider and VerticalDivider · ADR-0068

The [complete divider audit](tasks/divider_2026-11-29.md#pinned-flutter-api)
records the Flutter 3.47.2/Dart 3.13.2 constructor properties,
`Divider.createBorderSide`, scoped and application-wide theming, and
standalone `DividerThemeData.lerp`. Natively uses the pinned Material 3
defaults and the existing physical border radius. Device pixel evidence
covers both orientations and theme changes while mounted.

## Grouped list background · ADR-0069

Pinned Flutter 3.47.2 has no grouped canvas theme on ListView or its
ThemeData. Its ListTileThemeData color fields configure individual rows and
row states. Natively's GroupedListThemeData exposes a single canvas
`backgroundColor` and resolves it through the existing Theme scope.
`ThemeData.groupedListTheme` supports construction, copy and value
comparison. The widget and its scroll ownership stay the same as the
color changes. Platform defaults and earlier host behavior are described
in [ADR-0069](adr/0069-native-list-tiles-and-sections.md#grouped-list-background-ownership).

## Implicit layout animations · ADR-0067

Verified against Flutter 3.47.2 and Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The
[complete constructor and field audit](tasks/implicit_layout_animation_2026-11-28.md#pinned-flutter-api)
covers AnimatedContainer, AnimatedPadding, AnimatedAlign, AnimatedPositioned
and AnimatedPositionedDirectional. The
[pinned oracle](../tool/flutter_implicit_animation_oracle/README.md) establishes
initial values, retargeting, curve and duration updates, callback lifecycle,
directional geometry and reduced-motion behavior. The task report records the
older-host policy and Natively's post-commit completion ordering.
The [background decoration amendment](tasks/animated_container_decoration_2026-11-28.md)
adds the pinned `decoration` argument and field, with a field-by-field
comparison of `BoxDecoration` and the native one-image-slot mapping.

The [AnimatedSize amendment and audit](tasks/remaining_public_apis_2026-12-02/animated-size-validation.md)
cover all pinned constructor arguments and fields, including
`reverseDuration`, child-driven retargeting, the unstable-child sequence,
native clipping and completion after the endpoint commit.

## Continuous native Slider · ADR-0071

The [pinned constructor audit](tasks/remaining_public_apis_2026-12-02/slider-decision.md#pinned-public-api)
and [verification](tasks/remaining_public_apis_2026-12-02/slider-validation.md)
cover the single native-by-default constructor and the continuous value
contract. The platform owns interim touch values and native accessibility
adjustments. Dart owns the requested value, which the host reconciles at the
native terminal boundary. Give this slice a bounded width. Public editing
boundary callbacks, discrete sliders and style overrides remain deferred.

## Adaptive native LinearProgressIndicator · ADR-0072

The [pinned constructor audit and platform evidence](tasks/remaining_public_apis_2026-12-02/linear-progress-validation.md)
cover numeric clamping, unknown progress, accessible naming and fitting.
On iOS a null value uses a centered UIKit spinner and changes the fitted
height. On Android it uses the native indeterminate linear mode.

## Stock single-selection SegmentedButton · ADR-0073

The [pinned SegmentedButton and ButtonSegment audit](tasks/remaining_public_apis_2026-12-02/segmented-button-decision.md#pinned-flutter-audit)
and [native evidence](tasks/remaining_public_apis_2026-12-02/segmented-button-validation.md)
cover controlled single selection, retained reorder, disabled state,
accessibility and preferred fit. Plain `Text` labels retain the Flutter
spelling with platform typography and selection appearance. The slice
requires one listed selection and horizontal segments.

## Attached native RefreshIndicator · ADR-0074

The [pinned constructor audit](tasks/remaining_public_apis_2026-12-02/refresh-indicator-decision.md#pinned-flutter-audit)
and [native and packaging verification](tasks/remaining_public_apis_2026-12-02/refresh-indicator-validation.md)
cover native pull, one pending `onRefresh` Future and a top-only attached
controller extension. The admitted placement is one ordinary forward
vertical scroll. UIKit and AndroidX cancel the tested armed pulls. The pinned
Flutter Material oracle starts a refresh after the tested armed cancellation.

## Native showTimePicker and TimeOfDay · ADR-0075

Verified the Flutter 3.47.2 signatures at
`d3b14c876900e553bc736ca19295fc09e3853e8e` and exercised the pinned
result and value oracle. The [parameter audit](tasks/remaining_public_apis_2026-12-02/time-picker-decision.md#pinned-flutter-surface)
classifies the full function and value surface. Admitted function arguments
are `context`, `initialTime`, `useRootNavigator` and `routeSettings`.
`isTimePickerSupported` is a Natively capability query.

The picker uses UIKit's stock time wheels in a sheet and MDC's stock time
dialog on Android. Done during a moving UIKit wheel can return the previous
committed time. Cancel and programmatic dismissal return null. Older host
builds report unavailable and reject a direct request before navigation.
See the [independent native checks](tasks/remaining_public_apis_2026-12-02/time-picker-validation.md).

## Native showDatePicker · ADR-0076

Verified the Flutter 3.47.2 signatures, calendar field normalization and
typed result at `d3b14c876900e553bc736ca19295fc09e3853e8e`. Admitted
arguments are `context`, `initialDate`, `firstDate`, `lastDate`,
`useRootNavigator` and `routeSettings`. Native Done stays disabled before a
selection. A confirmed Gregorian civil day returns a local `DateTime`.
`isDatePickerSupported` is a Natively extension. See the [full parameter audit](tasks/remaining_public_apis_2026-12-02/date-picker-decision.md#pinned-flutter-parameters)
and [actual runtime checks](tasks/remaining_public_apis_2026-12-02/date-picker-validation.md).

## Native showDialog and AlertDialog · ADR-0077

The pinned Flutter 3.47.2 contract supplies an arbitrary builder and a
typed completion after explicit pop. The admitted arguments are `context`,
`builder`, `barrierDismissible`, `useSafeArea`, `useRootNavigator` and
`routeSettings`. UIKit presents the custom centered panel. The adapter sizes it within
the available region and handles backdrop taps and accessibility escape. Android Material controls the window and its custom-content
panel, outside touch and Back. The [full audit and public-path checks](tasks/remaining_public_apis_2026-12-02/show-dialog-validation.md)
cover retained text editing, native keyboard, resizing, lock and result.

The direct builder root `AlertDialog` presents the native platform alert.
Pinned Flutter uses Material for the ordinary constructor on iOS and
Cupertino for the adaptive constructor. Natively admits plain Text and
declared native dismissing actions. AlertDialog.custom admits mounted widget
title, content and actionArea with explicit pop. It is a Natively extension. The [full parameter audit](tasks/remaining_public_apis_2026-12-02/dialog-correction-review.md)
and [stock public verification](tasks/remaining_public_apis_2026-12-02/alert-dialog-validation.md)
document the deliberate differences and the first-builder environment.
The [December extension audit](tasks/remaining_public_apis_2026-12-02/dialog-extensions-validation.md)
updates slot admission and covers controller, prompt and Material list behavior.
Android-only `showDialog.androidBinding`, `AndroidAlertDialogOptions.binding`
and the `requireAndroidBinding` capability check extend the pinned Flutter
surface with application-owned native objects. The ordinary typed route
and all other parameter classifications remain unchanged.

## Native Glass surfaces · ADR-0065

`GlassContainer`, `GlassGroup`, `GlassStyle` and `GlassShape` are Natively
extensions. Flutter 3.47.2 at `d3b14c876900e553bc736ca19295fc09e3853e8e`
(Dart 3.13.2) declares none of them. The existing `EdgeInsetsGeometry` and
`BorderRadius` supply ordinary padding and corner values. The native glass
shape admits circular corners, and the group's merge distance is independent
of layout spacing. See the [native surface contract](adr/0065-native-glass-surfaces.md).

`GlassGroup.transition`, `GlassContainer.foregroundTransition`,
`GlassTransition` and `GlassForegroundTransition` are Natively extensions as
well. The Flutter Text, Image and Icon constructors are unaffected. The
foreground option uses the existing native rendering of admitted passive
Text, Image and Icon leaves. Existing shape, padding, spacing, style, tint,
interactivity and child slots keep their ordinary contracts. The morph is an
iOS presentation effect and Dart applies the final layout immediately.

`GlassContainer.symbol` is a Natively convenience constructor. It composes
the existing `SizedBox.square`, `Padding` and `Center` layout around an `Icon`.
It defaults to a capsule and opts into the existing foreground transition.
The ordinary `GlassContainer(child: ...)` constructor keeps its defaults.

## Router-wide policy · ADR-0031

Verified Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Flutter's widget `Router<T>`
accepts `key`, `routeInformationProvider`, `routeInformationParser`,
`routerDelegate`, `backButtonDispatcher` and `restorationScopeId`.
`Router.withConfig` accepts `key`, `config` and `restorationScopeId`; the
config groups the same provider, parser, delegate and Back dispatcher. These
parameters and corresponding properties are not admitted on Natively's
built-in Router because Natively uses a non-widget location driver with
Navigator-owned lifetimes and native Back. Flutter's widget-scoped `of`,
`maybeOf` and inherited widget lifecycle, and browser-history `navigate` and
`neglect` are outside that same contract. There are no newly deferred Flutter
Router parameters in this slice.

Natively admits its existing `routes`, `defaultLocation`, `refreshListenable`,
`debugLogDiagnostics` and optional `guard` as Natively-specific APIs.
Flutter's core library has no corresponding `NativeRoute`, `NativeRouteState`
or `RouteGuard`. The shared callback type stays unchanged. The Router-wide
guard uses matched leaf state and the existing policy and redirect contract.
[Router policy decision](adr/0031-router-policy-and-redirect-continuation.md#router-wide-guard-amendment)

`NativeRoute` admits `path`, `name`, `presentation`, `guard`, `builder` and
`routes` as Natively-specific parameters and properties. The builder can be
omitted when a guard is present and presentation has the default page value.
go_router 17.5.0 is the precedent for a redirect-only declaration that groups
child paths without contributing a Navigator page. Natively uses the existing
`guard` callback and supplies full destination state to builderless guards.
Page-route guards retain their existing prefix state. No Flutter-core Router
parameter is added, deferred or newly excluded by this change.
[Builderless route decision](adr/0031-router-policy-and-redirect-continuation.md#builderless-route-declarations)

`Router.errorBuilder` is a Natively extension. Flutter 3.47.2's core Router
and RouterConfig have no equivalent property. The matching name in go_router
17.5.0 is a precedent for a widget builder with route state. Natively calls
this callback only for a valid application URI with no authored match after
the Router-wide guard allows it. See [ADR-0030](adr/0030-router-location-and-driver-contract.md#accepted-amendment--unmatched-application-locations-29-november-2026).

## NavigationBar · ADR-0053

The [complete pinned NavigationBar, NavigationDestination and theme
inventory](tasks/phase_15_navigation_bar_production.md#complete-pinned-flutter-api-audit)
covers Flutter 3.47.2 / Dart 3.13.2 at revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Android supports scoped Material
label modes, tooltip text, background, elevation and indicator color in
both modes. Standalone Android also accepts preferred content height and a
keyboard padding policy. Both platforms admit per-destination disabled
activation and native badges in standalone and paired bars.

The intentional differences include a limit of two through five
destinations, Material's automatic default label visibility on Android,
native measurement and inset policies, and immediate UIKit selection in
standalone mode. `NavigationDestination.search` in standalone and paired
bars and destination badge strings are Natively extensions. No pinned
Flutter constructor changes with the standalone admission. UIKit owns Search presentation, clipping and accessibility
output. The inventory records each deferred or unadmitted baseline field.

ADR-0061 exercises the pinned `Widget icon` and `Widget? selectedIcon`
fields through passive composition. Compatible Dart widget identity,
asynchronous visual changes and the variant fallback use the existing
fields. The native destination remains the sole action and accessibility
target, so independently interactive children are outside this mapping.
Adaptive icons provide the authored alternative for older hosts.
[Artwork contract](adr/0061-passive-navigation-destination-artwork.md).

ADR-0059 adds experimental Android-native appearance through
`NavigationBarThemeData.android`. Its rounded indicator, ripple state
colors, named Material label roles, shared icon size and tints, and
outline shadow are scoped native counterparts. Android capability 3 adds
native indicator lengths, item padding and the label line limit.
These are Natively platform fields. Flutter's arbitrary
shape and typography representations, per-state icon metrics, and
Material surface elevation overlay remain outside the admitted
compatibility mapping. [Native audit](tasks/phase_15_navigation_bar_native_api_audit.md)

## Route-first NavigationBranch · ADR-0053

The Flutter 3.47.2 framework source at
`d3b14c876900e553bc736ca19295fc09e3853e8e` (Dart 3.13.2) contains no
`NavigationBranch`, `NavigationShell` or `NativeRoute` declaration.
These are Natively APIs. `NavigationBranch.routes` is the list of existing
`NativeRoute` definitions, `key` optionally overrides route-derived identity,
and `body` remains an alternative for existing explicitly keyed declarations.
The route-first amendment adds no property to Flutter's `Navigator`,
`Scaffold`, `NavigationBar` or `NavigationDestination`. Their applicable
bar and destination classifications remain in the
[paired shell audit](tasks/phase_15_navigation_shell_proposed_adr.md#flutter-api-fidelity-for-the-proposed-bar).
The [declaration and migration examples](tasks/phase_15_navigation_shell_implementation.md#route-first-branch-declarations)
show the Natively-specific identity, route scope and Dart inference rules.

### One iPad sidebar group · ADR-0055

`IOSNavigationBarOptions.sidebarGroup`, `IOSNavigationSidebarGroup` and
`IOSNavigationSidebarSection` are Natively platform extensions. Flutter
3.47.2 supplies no grouped navigation options on its Material
`NavigationBar` or `NavigationDestination`. The existing baseline
classification remains in force. The group contributes one ordinary
destination to the shell. An iPadOS 27 host with capability 9 can expose
its existing Router pages as UIKit sidebar rows. Standalone, compact
and older presentations use ordinary destinations with app-authored
section links. [Grouped navigation decision](adr/0055-grouped-navigation-and-compact-routing.md)

The scoped Android badge mapping consumes the existing
`ColorScheme.error` and `onError` roles without adding a
Flutter-compatible constructor field. `BadgeThemeData`, UIKit badge
tint through app error colors and cross-presentation color parity remain
outside this slice. `NavigationBar.ios.badgeAppearance` is a Natively
opt-in for the presented `UITabBarItem` backing.

The iOS tab viewport amendment reuses the [pinned primary scroll audit](#primary-scroll-correction--2026-10-13)
for the ScrollView, BoxScrollView, ListView, GridView and
SingleChildScrollView surfaces. The constructor and property inventories keep
their classifications. In an iOS 26+ direct branch page, an eligible
vertical primary scroll may use UIKit automatic insets and scroll edges
even without a managed AppBar. Declared application padding still contributes
to the scroll content. This is a Natively platform mapping.

The flat iOS presentation amendment admits `NavigationBar.ios` for the
standalone and paired compositions. The `IOSNavigationBarOptions` fields are
`mode`, `minimizeBehavior`, `prominentDestinationIndex`,
`automaticallyActivatesSearch` and `bottomAccessory`. These experimental
Natively extensions map UIKit controller policy. The standalone accessory
uses the same builder and the existing Scaffold footer. They add no
parameter to the pinned Flutter `NavigationBar`, `NavigationDestination`, theme or scroll
constructors. Flutter 3.47.2 / Dart 3.13.2 was checked at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing pinned
inventory keeps its classifications, including the deferred and unadmitted
Material fields. [Paired UIKit policies](NAVIGATION_BAR.md#paired-uikit-presentation-and-scroll-minimization)

ADR-0058 extends the existing Natively-specific `bottomAccessory` builder
to legacy iOS. The pinned Flutter constructor and property classifications
still apply. [Legacy iOS placement](adr/0058-legacy-ios-bottom-accessory.md)

## Application NavigationBar theme

ADR-0060 admits `ThemeData.navigationBarTheme`, its empty default and
`copyWith` replacement for the existing native component. Flutter's nearest
`NavigationBarTheme` wins as a complete value, followed by the application
theme. Explicit NavigationBar fields resolve before component defaults. This
admission covers the NavigationBar component field only.

| Flutter 3.47.2 surface | Natively classification |
| --- | --- |
| `ThemeData.navigationBarTheme` constructor, property and copy | Admitted. Empty application and local themes preserve native defaults. The existing Natively ThemeData value resolves this component field. |
| `NavigationBarTheme` key, data, child, of, wrap and dependent notification | Admitted. A missing scope also works outside an application Theme and yields an empty component value. |
| `NavigationBarThemeData.height` | Admitted for standalone Android, which uses native measurement and current inset policy. |
| `backgroundColor`, `elevation`, `indicatorColor`, `labelBehavior` | Admitted as native Material component defaults on Android. UIKit follows its existing appearance. |
| `shadowColor`, `indicatorShape`, `labelTextStyle`, `iconTheme`, `overlayColor` | The Flutter top-level declarations are outside admission. The explicit `.android` value offers bounded native counterparts for these categories. |
| `surfaceTintColor`, `labelPadding` | The Flutter paint overlay and arbitrary label padding are outside admission. The native item has its own Material surface and padding policies. |
| Data copyWith, equality, hashCode | Admitted for the existing native fields. |
| Data lerp and diagnostics | Deferred to theme interpolation and diagnostics respectively. |

[Application theme decision](adr/0060-navigation-bar-application-theme.md)


## Purpose

Natively aims for Flutter-like and, where explicitly claimed, Flutter-compatible Dart APIs.

This creates a strict rule:

> Natively must not invent Flutter-looking APIs and then describe them as Flutter-compatible.

## Two kinds of examples

Every code example in Natively documentation must be treated as one of two categories.

### 1. Public API example

A public API example is intended to show code a Natively developer may actually write.

If the API is described as Flutter-compatible, its:

- class name
- constructor shape
- named parameters
- parameter ownership
- default behaviour
- relevant type relationships

must be verified against the pinned Flutter compatibility baseline.

Example of valid Flutter structure:

```dart
Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
  ),
)
```

`borderRadius` is a property of `BoxDecoration`, not a direct `Container` constructor parameter.

A public example must never use convenient shorthand that changes the API shape.

### 2. Conceptual pseudocode

Conceptual pseudocode explains architecture rather than public API.

It must be labelled clearly, for example:

```text
Conceptual:
LayoutNode -> NativeNode -> PlatformObject
```

or:

```text
Pseudo-API, not public:
measure(request) -> metrics
```

Conceptual pseudocode must not be placed in a Dart code fence if doing so could make an AI or human reader believe it is a real public Dart API.

## Source of truth for Flutter-compatible APIs

When Natively claims compatibility, use this order:

1. pinned Flutter public API documentation
2. observable behaviour from the pinned Flutter SDK
3. Natively conformance fixtures
4. Natively specification

Do not derive public API shape from:

- memory
- another framework
- an old prototype
- AI-generated shorthand
- proprietary third-party implementation
- screenshots
- convenient internal representation

## Compatibility baseline

The current initial baseline is defined in:

`docs/COMPATIBILITY_BASELINE.md`

Every compatibility-sensitive task must use the exact pinned Flutter/Dart versions documented there.

### Box and listener builders

The [builder inventory](tasks/notez_builders_2026-11-27.md#pinned-api-audit)
covers every constructor parameter and relevant member of `LayoutBuilder`,
`ListenableBuilder` and `ValueListenableBuilder` at Flutter 3.47.2 /
Dart 3.13.2. Natively exports the three callback typedefs with their widgets.
The box builder uses Natively's scoped layout and failure policies.
Its concrete update hook and the listener lifecycle are admitted.
Flutter-specific render-object and animation inheritance, speculative
intrinsics, dry layout and sliver-builder extension APIs remain outside the
admitted surface.

## Public API admission

Before adding a Flutter-compatible public API, record:

```text
Flutter class:
Flutter library:
Flutter constructor/signature checked:
Flutter version:
Parameters intentionally supported:
Parameters intentionally unsupported:
Natively semantic differences:
Conformance fixtures:
```

## Mandatory completeness audit

Every task that adds, changes, or closes a Flutter-like public API must audit the **entire relevant pinned-baseline surface**, not only the parameters named in the task.

For every constructor parameter and relevant public property, record exactly one classification:

1. **Admitted now** — implemented and verified through an approved native/platform capability.
2. **Deferred** — a concrete native implementation path is known, but ownership belongs to an explicitly named later subsystem or roadmap phase.
3. **Not admitted** — no approved cross-platform native mapping has been established, or matching the Flutter contract would require Natively to own custom rendering, gestures, selection UI, menus, overlays, or other behaviour that the native-first architecture deliberately leaves to the operating system.

The audit is required twice:

- **before implementation**, so scope is based on the real Flutter API rather than memory; and
- **before completion**, so newly discovered omissions cannot silently escape the phase.

A class, constructor, feature, or roadmap phase must not be described as complete while any pinned-baseline parameter/property is unaudited.

`Deferred` and `not admitted` are not synonyms. Use `deferred` only when a concrete native implementation route is already identified. Otherwise record the API as `not admitted` pending native-capability proof.

## Partial compatibility

Natively may intentionally support only part of a Flutter API.

If so, document it precisely.

Good:

```text
Natively supports Container.padding, alignment, constraints and decoration.
foregroundDecoration is currently unsupported.
```

Bad:

```text
Container is supported.
```

when important parameters are silently ignored.

## API shape versus implementation

Natively may use a radically different internal implementation while retaining compatible public syntax.

For example:

```text
Flutter implementation:
RenderObject / painting stack

Natively implementation:
Element / Dart layout / NativeNode / UIKit or Android View
```

That is acceptable.

Compatibility is about the documented public contract, not copying Flutter internals.

## No false convenience parameters

Do not add parameters merely because they make native implementation easier.

For example, if Flutter expresses rounded Container corners through:

```dart
Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
  ),
)
```

Natively must not casually introduce:

```dart
Container(
  borderRadius: ...,
)
```

and still call that API Flutter-compatible.

A Natively-specific convenience API may exist only if:

- it is deliberately designed
- it is clearly documented as Natively-specific
- it does not masquerade as Flutter source compatibility
- an API design review accepts it

## Verification rule for AI agents

Before implementing or documenting a Flutter-compatible widget, an AI agent MUST verify the actual public Flutter API for the pinned baseline.

The task report must include:

```text
Flutter API verified: yes
Flutter baseline:
Source/API class inspected:
Intentional deviations:
```

If verification is unavailable, the agent must not guess.

## Examples are normative

For public API docs, examples are part of the contract.

An incorrect example is considered a documentation bug and must be fixed.

## Internal APIs

Internal Natively types do not need to copy Flutter internal class structures.

Types such as:

```text
NativeNode
MutationBatch
RuntimeAdapter
```

are Natively architecture concepts and should be designed for Natively rather than made artificially Flutter-shaped.

## Clean-room rule

API fidelity does not authorise copying implementation code.

Natively can match public APIs and observable semantics while maintaining an independently designed implementation.

## Phase 2 verification record

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Source/API classes inspected:

- `Size`
- `Offset`
- `Rect`
- `EdgeInsets`
- `Alignment`
- `BoxConstraints`
- `SizedBox`
- `Padding`
- `Align`
- `Center`

### Phase 2 compatibility scope

Phase 2 implements a deliberately limited, experimental compatibility surface for Natively's pure Dart constraints-based layout kernel.

The implemented surface is sufficient for the Phase 2 roadmap milestone, but it does not claim complete Flutter API coverage.

The authoritative public status remains `experimental` in `docs/SUPPORTED_SURFACE.md`.

### Geometry

#### `Size`

Parameters and behaviour intentionally supported:

- immutable width and height values
- equality and hashing
- supported arithmetic used by the Phase 2 layout kernel
- origin-based geometry helpers used by the documented Phase 2 surface
- positive-infinity semantics for the supported surface
- zero-safe `aspectRatio` behaviour

Parameters and behaviour intentionally unsupported:

- Flutter geometry APIs not required by the documented Phase 2 surface

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `Offset`

Parameters and behaviour intentionally supported:

- immutable dx and dy values
- equality and hashing
- supported vector arithmetic
- positioning operations required by Phase 2

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the documented Phase 2 subset

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `Rect`

Parameters and behaviour intentionally supported:

- construction and derived geometry required by Phase 2
- supported containment/intersection-style operations used by the layout kernel
- inset/deflation interactions required by the documented surface

Parameters and behaviour intentionally unsupported:

- Flutter `Rect` APIs outside the documented Phase 2 subset

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `EdgeInsets`

Parameters and behaviour intentionally supported:

- concrete edge insets
- `EdgeInsets.all(...)`
- inset arithmetic required by `Padding`
- size/rect deflation required by the Phase 2 layout kernel

Parameters and behaviour intentionally unsupported:

- the broader Flutter `EdgeInsetsGeometry` abstraction
- directional inset APIs not implemented in Phase 2

Natively semantic differences:

- Natively Phase 2 `Padding` accepts concrete `EdgeInsets` rather than Flutter's broader `EdgeInsetsGeometry`

#### `Alignment`

Parameters and behaviour intentionally supported:

- concrete x/y alignment values
- common alignment constants required by Phase 2
- offset calculation required by `Align` and `Center`

Parameters and behaviour intentionally unsupported:

- the broader Flutter `AlignmentGeometry` abstraction
- directional alignment APIs not implemented in Phase 2

Natively semantic differences:

- Natively Phase 2 `Align` accepts concrete `Alignment` rather than Flutter's broader `AlignmentGeometry`

### `BoxConstraints`

Flutter class: `BoxConstraints`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- min/max width and height constraints
- tight constraints
- loose constraints
- `tightFor`
- expansion
- boundedness queries
- tightness queries
- width/height constraining
- size constraining
- deflation
- enforcement
- invariant validation

Parameters and behaviour intentionally unsupported:

- Flutter `BoxConstraints` APIs outside the Phase 2 surface

Natively semantic differences:

- the public Phase 2 API is intentionally narrower than Flutter's complete `BoxConstraints` API

### `SizedBox`

Flutter class: `SizedBox`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `width`
- `height`
- `child`
- the documented Phase 2 constructor surface implemented by Natively

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the implemented Phase 2 `SizedBox` surface

Natively semantic differences:

- layout is executed by Natively's `LayoutNode` system rather than Flutter's rendering implementation
- this internal implementation difference is not itself a public API incompatibility

Conformance fixtures:

- `tool/conformance/fixtures/sized_box_tight.json`
- `tool/conformance/fixtures/sized_box_override.json`

### `Padding`

Flutter class: `Padding`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `padding` (required and non-null; there is no automatic `MediaQuery.padding`
  default on `Padding`)
- `child`

Parameters and behaviour intentionally unsupported:

- `EdgeInsetsGeometry` values other than concrete `EdgeInsets`
- directional padding semantics not implemented in Phase 2

Natively semantic differences:

- Flutter accepts `EdgeInsetsGeometry`; the Phase 2 Natively surface intentionally accepts `EdgeInsets`

Current-surface clarification (2026-11-20): the Phase 2 limitations above are
historical. Phase 10 admits `EdgeInsetsGeometry` and directional resolution, as
recorded in `SUPPORTED_SURFACE.md`. The complete application constructor remains
`Padding({key, required padding, child})`: all three parameters and the `padding`
property are admitted in the current experimental surface. The required,
non-null shape was rechecked against Flutter 3.47.2 revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, `widgets/basic.dart`.
Flutter RenderObject creation/update and diagnostic overrides are not admitted
extension APIs; Natively uses its own layout-node contract. Automatic nullable
padding belongs to documented scroll-view behavior, not this widget.

Conformance fixtures:

- `tool/conformance/fixtures/padding_basic.json`

### `Align`

Flutter class: `Align`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `alignment`
- `widthFactor`
- `heightFactor`
- `child`

Parameters and behaviour intentionally unsupported:

- `AlignmentGeometry` values other than concrete `Alignment`
- directional alignment semantics not implemented in Phase 2

Natively semantic differences:

- Flutter accepts `AlignmentGeometry`; the Phase 2 Natively surface intentionally accepts `Alignment`

Conformance fixtures:

- `tool/conformance/fixtures/align_center.json`

### `Center`

Flutter class: `Center`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `widthFactor`
- `heightFactor`
- `child`
- centred alignment semantics through the Phase 2 alignment implementation

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the documented Phase 2 surface

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

Conformance fixtures:

- `tool/conformance/fixtures/nested_acceptance_001.json`

### Conformance status

The Phase 2 conformance fixtures and Natively-side runner satisfy the roadmap requirement that conformance fixtures exist for the implemented primitives.

They do not, by themselves, establish reproducible Flutter-oracle provenance.

Therefore:

- the Phase 2 roadmap milestone may be marked `COMPLETE`
- the Phase 2 public compatibility surface remains `experimental`
- promotion from `experimental` to `supported` requires a reproducible Flutter-oracle generation path or equivalent retained evidence

### Phase 2 verification summary

```text
Flutter API verified: yes
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2
Source/API class inspected: Size, Offset, Rect, EdgeInsets, Alignment,
                            BoxConstraints, SizedBox, Padding, Align, Center
Intentional deviations: documented above
```

## Phase 11 scrolling API verification record

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Source/API classes inspected:

- `ScrollView`
- `BoxScrollView`
- `ListView`
- `GridView`
- `SingleChildScrollView`
- Material `Scrollbar`

### PageView and PageController

The complete
[PageView and PageController inventory](adr/0066-native-page-view.md#pinned-api-inventory)
uses Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The experimental slice keeps
full-viewport page layout, rounded center observation and page-based
controller operations. Native settling and the finite single-position
controller contract are intentional differences. The separate pinned
[Flutter oracle](../tool/flutter_page_view_oracle/README.md) checks the shared
semantics.

### Primary-scroll correction — 2026-10-13

Pre/post audit: Flutter **3.47.2 / Dart 3.13.2**, Flutter commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`,
`packages/flutter/lib/src/widgets/{scroll_view,single_child_scroll_view,primary_scroll_controller}.dart`.
All ScrollView/BoxScrollView/ListView/GridView constructors and
SingleChildScrollView retain Flutter's nullable `bool? primary`, default `null`.
**Only `primary` changes from omitted to admitted in this correction.**
The complete constructor/property inventory below preserves other classifications.
Rows apply wherever the named parameter is present in the pinned constructor;
ListView includes default/builder/separated/custom, GridView includes
default/builder/custom/count/extent.

| Pinned parameter/property | Classification | Mapping / boundary |
| --- | --- | --- |
| `key`, `scrollDirection`, `controller`, `keyboardDismissBehavior` | admitted now, unchanged | Existing identity, native axis/offset/controller/dismissal owners. |
| `reverse` | admitted now, corrected 2026-11-08 | Offset zero at the trailing edge; content shorter than the viewport now anchors to that edge (Dart lazy viewport reports content at least viewport-long). Oracle-verified against pinned Flutter 3.47.2, cases A/H in [shrinkWrap task](tasks/scroll_view_shrink_wrap_2026-11-08/README.md). |
| `shrinkWrap` | admitted now, experimental (2026-11-08) | Dart LazyScrollLayoutNode sizes the main axis to the natural content extent clamped to constraints; not a relayout boundary while wrapping. Oracle cases B-G, I, J. Intentional deviation: a shrink-wrapped view is never an automatic iOS route content scroll view; `primary: true` with `shrinkWrap: true` throws `ArgumentError`. |
| `keepsEndVisible` (Natively extension) | admitted now, experimental (2026-11-08) | Not a Flutter parameter; Flutter chat applications use `reverse`. [ADR-0049](adr/0049-scroll-view-keeps-end-visible.md): native iOS/Android scroll hosts keep an at-end position at the end through viewport and content-extent changes in their layout pass; platform-owned positions and explicit commands win; opens at the end when `initialScrollOffset` is 0. |
| `primary` | admitted now, experimental | `primary ?? (controller == null && scrollDirection == Axis.vertical)`; `true` plus controller throws `ArgumentError`. |
| BoxScrollView/SingleChildScrollView `padding`; SingleChildScrollView `child` | admitted now, unchanged | Structural composition; managed-primary exception below. |
| `cacheExtent` | admitted now, unchanged | Pixel extent only; Flutter deprecates it in favour of `scrollCacheExtent`. |
| `children`, `childrenDelegate`, `itemBuilder`, `itemCount`, `separatorBuilder`, `findChildIndexCallback`, ListView.separated `findItemIndexCallback` | admitted now, unchanged | Existing finite-child lazy layout/reconciliation. Nullable/infinite Flutter builder counts remain outside this subset. |
| ListView `itemExtent`; GridView `gridDelegate`, `crossAxisCount`, `maxCrossAxisExtent`, `mainAxisSpacing`, `crossAxisSpacing`, `childAspectRatio`, `mainAxisExtent` | admitted now, unchanged | Existing fixed/list and admitted grid delegate strategies. |
| `physics`, `scrollBehavior`, `dragStartBehavior`, `clipBehavior`, `hitTestBehavior` | not admitted, unchanged | No approved mapping of arbitrary Flutter gesture/physics/painting policies. |
| `center`, `anchor`, `paintOrder` | not admitted, unchanged | No approved sliver-centred/paint-order native viewport contract. |
| `scrollCacheExtent`, `prototypeItem`, `itemExtentBuilder` | deferred, unchanged | Future lazy-viewport strategy/cache extensions; no API admission here. |
| `restorationId` | deferred, unchanged | Future scroll restoration subsystem. |
| `semanticChildCount`, `addAutomaticKeepAlives`, `addRepaintBoundaries`, `addSemanticIndexes` | not admitted, unchanged | Flutter sliver semantics/retention/painting policies have no approved equivalent public mapping. |
| PrimaryScrollController inheritance/attachment | not admitted, unchanged | No inherited controller lookup or automatic attachment is introduced. |

Intentional native deviation: Flutter resolves unspecified primary through
`PrimaryScrollController.shouldInherit` (including platform/axis policy).
Natively uses the owner-approved formula above solely to designate native route
content. The existing presentation root bounds selection: the first eligible
scroll in tree order wins; descendants inside another scroll viewport cannot
win, even when the outer scroll opts out. `primary: false` opts out. Covered,
nested and sibling routes have independent associations.

On managed iOS AppBar pages, the route controller associates the selected scroll
with `setContentScrollView(_:for: .top)` and only that scroll uses `.automatic`.
Its viewport is full bleed regardless of `extendBodyBehindAppBar`; no Scaffold
top allocation, synthetic top scroll padding or duplicate Dart top/bottom safe
padding is applied. Explicit application padding remains explicit. Residual
media top/bottom padding is consumed only inside this selected scroll. Other
scrolls retain `.never`. On ordinary iOS AppBar pages, the default Scaffold
body consumes the residual native top safe inset when it has no designated
automatic content scroll. An explicitly extended body keeps the inset in
media for explicit use. See [ADR-0023](adr/0023-native-navigation-and-routing.md#accepted-amendment-resting-body-below-an-ordinary-ios-appbar).
No-AppBar pages are unchanged.

`primary` is currently **iOS-effective**. Android accepts it without changing
scroll behaviour. Android AppBarLayout lift-on-scroll target association is
**deferred to Android native chrome integration**, not claimed by this API.

Tests: `scroll_api_fidelity_test.dart`, `icon_button_app_bar_test.dart`, existing
`box_scroll_view_media_query_padding_test.dart`, and iOS
`testRouteContentScrollAssociationSurvivesPopAcknowledgement`. Runtime geometry
and the separate unresolved swipe result are recorded in the AppBar task record.

### Phase 11 compatibility scope

The Phase 11 public type hierarchy follows Flutter where that hierarchy maps
cleanly to Natively's native scrolling architecture: `ListView` and `GridView`
extend `BoxScrollView`, which extends `ScrollView`. `SingleChildScrollView` and
`Scrollbar` remain separate `StatelessWidget` APIs.

Natively does not mirror Flutter constructor options that require behaviour the
current native hosts do not implement. Those options are omitted from the
public API rather than accepted and rejected at runtime. The native-backed
scroll host and lazy viewport remain internal implementation details.

Parameters intentionally supported:

- vertical and horizontal `scrollDirection`
- `reverse`
- explicit `ScrollController`
- `padding`
- pixel `cacheExtent`
- fixed `itemExtent` for `ListView`
- existing `ListView`/`GridView` child delegates and finite lazy builders
- native `Scrollbar` opt-in using the platform scroll indicator
- `Scrollbar.controller` when it is the same controller as the descendant scrollable
- `ScrollViewKeyboardDismissBehavior.manual` and `onDrag` on
  `SingleChildScrollView`, `ScrollView`, `ListView`, and `GridView`

Intentional omissions until native semantics exist:

- `PrimaryScrollController` inheritance
- custom `ScrollPhysics` and `ScrollBehavior`
- viewport-relative cache extent
- scroll restoration
- non-default drag, clip, or hit-test policies
- `prototypeItem` and `itemExtentBuilder`
- semantic child-count overrides and automatic keep-alive/repaint/semantic flags
- persistent/custom-painted scrollbar thumbs and tracks, thickness/radius styling,
  notification filtering, explicit scrollbar interaction, and orientation

Intentional deviations:

- Natively preserves Flutter's `ScrollView` -> `BoxScrollView` ->
  `ListView`/`GridView` type relationship, but the constructor surface is a
  native-supported subset rather than a source-complete Flutter clone.
- Outside the managed iOS primary-scroll deviation above, `BoxScrollView` matches Flutter's null-padding behaviour: ambient `MediaQuery.padding` is consumed only on the scroll main axis, explicit padding replaces it, and already-consumed ancestor insets are not re-added.
- Material `Scrollbar` is represented by the platform-native transient
  indicator rather than Flutter's `RawScrollbar` painting stack.
- Flutter permits a nullable `keyboardDismissBehavior` so a `ScrollBehavior`
  can supply the default. Natively has no admitted ambient `ScrollBehavior`;
  null therefore resolves to `manual`. `onDrag` uses UIKit's native on-drag mode
  and Android's native IME hide request after touch slop, rather than emulating
  Flutter's gesture arena. The experimental `interactive` enum value is a
  Natively extension absent from pinned Flutter 3.47.2: UIKit owns reversible
  dismissal; Android uses the documented immediate-on-drag fallback. Independent
  host capability 1 is required; omitted/null remains manual.

Conformance coverage:

- `packages/natively_widgets/test/scroll_api_fidelity_test.dart`
- `packages/natively_widgets/test/box_scroll_view_media_query_padding_test.dart`
- `packages/natively_widgets/test/scrollbar_test.dart`
- existing `scroll_view_test.dart`, `list_view_test.dart`, and `grid_view_test.dart`

## Phase 12 API-fidelity closure: `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich`

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Source/API classes inspected:

- `InlineSpan`
- `TextSpan`
- `TextStyle`
- `Text`
- `Text.rich`
- `SelectableText`
- `SelectableText.rich`
- `SelectableText.selectionEnabled`

### `InlineSpan` / `TextSpan` constructor audit

Phase 12 introduced Natively's `InlineSpan` / `TextSpan` model, so their pinned Flutter 3.47.2 public constructor/property surface is audited here as part of the same closure. Flutter's paragraph-builder/traversal methods are rendering-framework internals and are not source-compatibility promises for Natively's native attributed-text model; the user-facing constructor/properties are the relevant fidelity surface.

| Flutter parameter/property | Phase 12 classification | Natively decision |
| --- | --- | --- |
| `InlineSpan.style` / `TextSpan.style` | admitted now, partial `TextStyle` surface | Style inheritance is flattened once into the shared attributed-text representation used by native measurement and rendering. |
| `TextSpan.text` | admitted now | Maps to a contiguous native attributed-text run. |
| `TextSpan.children` | admitted now for admitted `InlineSpan` subclasses | Recursive `TextSpan` trees are supported. `WidgetSpan` is not admitted, so the current child surface is text spans only in practice. |
| `recognizer` | not admitted | Flutter dispatches arbitrary framework `GestureRecognizer`s against span hit-test ranges. Natively would need its own per-run gesture/hit-test layer rather than leaving interaction to the native text control. |
| `mouseCursor` | not admitted | Flutter mouse-tracker cursor semantics are framework-owned and no Phase 12 native mobile text-run cursor contract exists. |
| `onEnter`, `onExit` | not admitted | Flutter pointer-hover callbacks depend on framework span hit testing/mouse tracking rather than native read-only text selection semantics. |
| `semanticsLabel` | not admitted pending per-range accessibility proof | Whole-control `semanticsLabel` has a clean native mapping; replacing accessibility speech for arbitrary subranges does not yet have a proven equivalent contract on both supported platforms. |
| `semanticsIdentifier` | not admitted pending per-range accessibility identity proof | No approved cross-platform native contract exists for stable automation identifiers attached to arbitrary text ranges. |
| `locale` | not admitted pending text-locale architecture | Native attributed text systems have locale/language mechanisms, but Natively has not yet admitted a public locale model with verified shaping and accessibility semantics. |
| `spellOut` | not admitted pending per-range accessibility speech proof | Both platforms have accessibility speech facilities, but exact inherited per-span Flutter semantics have not passed the native-capability gate. |

No `TextSpan` constructor parameter in the pinned baseline is left unaudited.

### `SelectableText` / `SelectableText.rich` constructor audit

Both Flutter constructors expose the same named-parameter surface; only the positional content parameter differs (`String data` versus `TextSpan textSpan`). Natively applies the same classification to both constructors.

Both Natively constructors resolve their ambient text scale from the nearest
`MediaQuery`. A mounted control uses its native root's scale when there is no
local text scale. Plain and rich native paint use the same effective scale as
their measurement. Per-widget scalar and `TextScaler` parameters remain
outside this `SelectableText` contract.

| Flutter parameter/property | Phase 12 classification | Natively decision |
| --- | --- | --- |
| `data` / `textSpan` | admitted now | Plain and attributed content map to one native read-only text control. |
| `key` | admitted now | Uses Natively's existing widget identity/reconciliation contract. |
| `style` | admitted now, partial `TextStyle` surface | Uses the text-style properties already admitted by the text system; unsupported `TextStyle` members remain governed by their own surface audit. |
| `textAlign` | admitted now, partial enum surface | `left`, `right`, `center`, `start`, `end`; `start`/`end` resolve using effective direction. `justify` remains outside the admitted enum surface until parity is proven for the supported Android range. |
| `textDirection` | admitted now | Maps to UIKit semantic content direction and Android native text direction. |
| `enableInteractiveSelection` | admitted now | Maps to `UITextView.isSelectable` and Android `TextView.setTextIsSelectable`. Defaults to `true`. |
| `selectionEnabled` getter | admitted now | Mirrors `enableInteractiveSelection`, matching Flutter's public getter contract. |
| `onTap` | admitted now | Uses native tap/click delivery. UIKit's recognizer does not cancel `UITextView` touches, so native selection interaction remains platform-owned. |
| `semanticsLabel` | admitted now | Maps to native accessibility labels (`accessibilityLabel` / `contentDescription`). |
| `focusNode` | deferred to Phase 13 | Both platforms have native focus, but public focus ownership and lifecycle belong to Natively's text-input/focus subsystem. |
| `autofocus` | deferred to Phase 13 | Depends on the same public focus lifecycle as `focusNode`. |
| `onSelectionChanged` | deferred to Phase 13 | Native selection-change observation exists, but admitting Flutter's callback requires Natively's public `TextSelection`/selection-cause model and lifecycle contract. |
| deprecated `textScaleFactor` / `textScaler` | deferred to Phase 15 adaptive typography | Phase 10 already propagates ambient text scale. Per-widget Flutter `TextScaler` fidelity requires a public scaling strategy model rather than another ad-hoc scalar. |
| `minLines` / `maxLines` | not admitted pending viewport/line-limit parity | Android exposes line limits directly, but the current iOS read-only `UITextView` contract and Natively intrinsic layout do not yet have a proven cross-platform mapping for Flutter's combined minimum/maximum line and scrolling semantics. |
| `strutStyle` | not admitted pending native typography proof | No approved cross-platform mapping for Flutter `StrutStyle` semantics has been established. |
| `showCursor` | not admitted | Flutter controls a framework-rendered caret; Natively leaves the read-only native selection/caret presentation to UIKit/Android. |
| `cursorWidth`, `cursorHeight`, `cursorRadius`, `cursorColor` | not admitted | Exact Flutter caret geometry/painting controls do not have an approved equivalent across both native platforms without custom selection UI. |
| deprecated `toolbarOptions` | not admitted | Natively intentionally uses the operating system's native selection/action menu rather than reproducing Flutter's toolbar configuration. |
| `selectionColor` | not admitted | Android exposes a highlight colour, but UIKit has no equivalent simple `UITextView` property matching Flutter's selection-paint contract; implementing parity would require custom selection-highlight UI. Native platform defaults remain authoritative. |
| `selectionHeightStyle`, `selectionWidthStyle` | not admitted | These are Flutter selection-paint geometry controls; Natively does not custom-render native text selection. |
| `dragStartBehavior` | not admitted | Flutter gesture-arena behaviour is not a native selectable-text control property. |
| `selectionControls` | not admitted | Flutter permits custom selection handles/toolbars. Natively deliberately leaves handles and menus to UIKit/Android. |
| `scrollPhysics`, `scrollBehavior` | not admitted for Phase 12 | They are Flutter scrolling abstractions. Phase 12's native selectable control is intentionally non-scrolling and participates in Natively's surrounding scroll system instead. |
| `textHeightBehavior`, `textWidthBasis` | not admitted pending native paragraph-layout proof | Exact Flutter paragraph-layout semantics have no approved cross-platform mapping in the current text system. |
| `contextMenuBuilder` | not admitted | A Flutter widget-builder menu would replace the native selection/action menu and violate native ownership. |
| `magnifierConfiguration` | not admitted | Natively uses each platform's native magnifier behaviour and does not recreate Flutter's configurable magnifier layer. |

### `TextStyle` constructor/property audit used by Phase 12

Phase 12 rich text reuses the foundational `TextStyle` introduced in Phase 6. Because `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich` all expose that type, the pinned Flutter 3.47.2 constructor surface is explicitly classified here rather than treating the current five-field subset as implicitly complete.

| Flutter parameter/property | Phase 12 classification | Natively decision |
| --- | --- | --- |
| `color` | admitted now | Native foreground text colour; render-only for measurement invalidation. |
| `fontSize` | admitted now | Native font size and intrinsic measurement identity. |
| `fontWeight` | admitted now | Native font weight and intrinsic measurement identity. |
| `fontStyle` | admitted now | Native normal/italic face selection and intrinsic measurement identity. |
| `fontFamily` | admitted now | Native family resolution on both platforms. |
| `inherit` | deferred to Phase 15 Theme and Adaptive Design Systems | Flutter-style inherited/default text-style resolution belongs to the theme/default-style layer; `TextSpan` ancestry already performs explicit span-style inheritance independently. |
| `backgroundColor` | not admitted pending attributed-text parity proof | Both platforms have attributed background mechanisms, but plain/rich measurement/render/update parity has not yet passed the capability gate. |
| `letterSpacing` | not admitted pending measurement/render parity proof | Native controls expose character spacing, but Phase 6/12 measurement identity and attributed measurement do not yet carry it end-to-end. |
| `wordSpacing` | not admitted pending measurement/render parity proof | No completed cross-platform native measurement/render contract exists yet. |
| `textBaseline` | not admitted | Flutter baseline alignment semantics are part of its paragraph/layout model and no equivalent public native-control contract has been established. |
| `height` | not admitted pending line-height parity proof | Native paragraph line-height controls exist, but Phase 6 explicitly left line-height semantics outside the admitted measurement contract. |
| `leadingDistribution` | not admitted | Flutter's leading distribution is a paragraph-layout semantic with no approved equivalent native-control contract. |
| `locale` | not admitted pending locale/shaping proof | Locale-aware glyph shaping and accessibility require a dedicated native text-locale contract. |
| `foreground` / `background` `Paint` | not admitted | Flutter `Paint` is a renderer-owned abstraction and is not a native text-control property. |
| `shadows` | not admitted pending native parity proof | Native text shadow facilities differ and rich multi-shadow semantics have not been proven cross-platform. |
| `fontFeatures` | not admitted pending native font-feature model | CoreText/UIKit and Android expose font-feature mechanisms, but Natively has no public cross-platform feature model yet. |
| `fontVariations` | not admitted pending variable-font model | Native variable-font APIs exist, but no admitted cross-platform Natively contract exists. |
| `decoration`, `decorationColor`, `decorationStyle`, `decorationThickness` | not admitted pending attributed-decoration parity proof | Underline/strike facilities exist natively, but Flutter's combined decoration styles/thickness semantics are not yet proven across the supported native controls. |
| `debugLabel` | not admitted | Flutter diagnostic-only metadata has no runtime native rendering semantic. |
| `fontFamilyFallback` / `package` | not admitted pending font-resolution architecture | Natively currently resolves one native family name; Flutter package-prefixed/fallback-family resolution requires a separate asset/font-resolution contract. |
| `overflow` | not admitted pending paragraph-overflow proof | Governed by the same native paragraph-layout audit as `Text.overflow`; fade/visible semantics do not map directly to both native controls. |

No Flutter 3.47.2 `TextStyle` constructor field used by these text widgets is left unaudited. The current small public `TextStyle` remains intentional rather than accidental.

### `Text` / `Text.rich` constructor audit relevant to Phase 12

8 November 2026 current Text/Text.rich amendment: the complete updated pinned
constructor/property and associated TextStyle/InlineSpan/default/scaling inventory
is [recorded here](tasks/native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md).
Sections A/C are implemented and experimentally admitted: DefaultTextStyle
resolution, TextStyle.inherit/overflow, explicit per-widget scaling, softWrap, all
four overflow modes and inherited maxLines on the existing native paragraph path.
Plain/rich use a retained NativeParagraph allocation and passive UITextView/TextView
paint child. Explicit newline/noWrap, native direction/alignment and
native metrics share configuration with mounted paint. Single-line native button
and plain-title projections keep their established owners and restrictions.

The [accepted bounded overflow amendment](tasks/native_text_line_limits_2026-11-08/TEXT_CONTRACT_DECISION.md#c-accepted-bounded-overflow-production-amendment)
defines native truncation, masking and visible paint with bounded accessibility
and touch allocation. No omitted Text, style, span, locale, selection or typography
parameter is implicitly supported. Native glyph metrics and fallback fonts differ
intentionally from Flutter. The Text-only amendment does not change SelectableText
or TextField scaling/inheritance contracts. Fresh independent tests and actual Chat
acceptance are linked from the inventory; unavailable checks remain explicit.

Historical Phase 12 inventory follows, superseded for ordinary Text only by the
current amendment above. Phase 12 introduced Text.rich, so both constructors were
audited against the same pinned baseline.

| Flutter parameter/property | Phase 12 classification | Natively decision |
| --- | --- | --- |
| `data` / `textSpan` | admitted now | Plain strings and attributed spans map to the native `text` content property. |
| `key` | admitted now | Existing Natively widget identity/reconciliation contract. |
| `style` | admitted now, partial `TextStyle` surface | Uses the currently admitted native-backed text-style subset; theme/default-style inheritance is part of Phase 15. |
| `textAlign` | admitted now, partial enum surface | `left`, `right`, `center`, `start`, `end`; directional values resolve against effective direction. |
| `textDirection` | admitted now | Maps to the native text/view direction on both platforms. |
| `semanticsLabel` | admitted now | Maps to native accessibility label/content description. |
| deprecated `textScaleFactor` / `textScaler` | deferred to Phase 15 adaptive typography | Ambient platform text scale is already supported; per-widget Flutter scaling strategy requires the Theme/Adaptive Typography model. |
| `strutStyle` | not admitted pending native typography proof | Flutter strut semantics do not yet have an approved cross-platform native mapping. |
| `locale` | not admitted pending shaping/locale proof | No public Natively locale-to-native text shaping contract has been established. |
| `softWrap` | not admitted pending paragraph-layout proof | Exact Flutter wrap semantics are not yet specified against UILabel/TextView/native attributed measurement. |
| `overflow` | not admitted pending paragraph-layout proof | Flutter clip/fade/ellipsis/visible semantics require a dedicated native parity audit. |
| `maxLines` | admitted now, experimental bounded native mapping | Optional positive signed-32-bit line limit for plain/rich Text; null is unlimited, clearing retains the label. Existing native measurement and UILabel.numberOfLines/TextView.maxLines agree. Native overflow clips without ellipsis; ambient DefaultTextStyle.maxLines inheritance is not admitted. Plain native button/AppBar title projections admit only null/1; TextWithTrailing rejects a body line cap. [Contract, complete audit and independent evidence](tasks/native_text_line_limits_2026-11-08/README.md). |
| `semanticsIdentifier` | not admitted pending accessibility identity proof | `semanticsLabel` has a clean native mapping; Flutter's semantics identifier does not yet have an approved equivalent contract across UIKit and Android. |
| `textWidthBasis` | not admitted pending native paragraph-layout proof | No approved cross-platform mapping for Flutter's width-basis measurement semantics. |
| `textHeightBehavior` | not admitted pending native paragraph-layout proof | No approved cross-platform mapping for Flutter's first/last ascent/descent height application semantics. |
| `selectionColor` | not admitted | Ordinary Natively `Text` is intentionally non-selectable because `SelectionArea`/`SelectableRegion` are not admitted; no framework selection paint is owned by `Text`. |

No constructor parameter in the pinned `Text` / `Text.rich` surface is left unaudited by Phase 12.

ADR-0037's owner-approved plain-Text projection narrows the ordinary physical
mapping only for an explicitly admitted TextButton branch. The actual
Text retains its Element/key/dependencies, but has no independent native label
or LayoutNode in that role. Standalone Text remains unchanged. This first subset
and its native fitting have completed the bounded ADR-0037 gates, as recorded in
the TextButton closure below. H2 now approves ordinary component wrappers through
normal mounted Elements; layout-producing and native terminals remain excluded.
No general Widget-child/physical-identity promise
follows from that experimental admission.

## Phase 13 API-fidelity closure: native text input

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Official source inspected: `material/text_field.dart`, `material/input_decorator.dart`,
`material/text_form_field.dart`, `services/autofill.dart`,
`services/text_input.dart`, `widgets/autofill.dart`, `widgets/editable_text.dart`,
`widgets/focus_manager.dart`, and `widgets/form.dart` at the `3.47.2` Flutter
tag.

Intentional deviation: Natively exposes a native-control subset. Omitted members
are classified below; omission never implies accidental support.

### `TextField` constructor

7 November 2026 bounded sizing amendment: the complete pinned constructor
inventory below remains unchanged. `tapTargetSize: MaterialTapTargetSize?` is an
additional **Natively extension**, absent from Flutter 3.47.2's 72 parameters
(revision `d3b14c876900e553bc736ca19295fc09e3853e8e`). Null preserves prior fitting;
non-null separates native fitted decoration from interaction height. Padded adds
a parent-constrained 48-unit target floor; shrinkWrap adds none. Native text and
padding still determine visible height and multiline/accessibility growth.
The complete source inventory and hashes are retained in
[pinned-api.json](tasks/native_control_sizing_2026-11-07/evidence/pinned-api.json).

| Flutter parameter/property | Classification | Natively decision |
| --- | --- | --- |
| `key` | admitted now | Existing widget/element identity. |
| `controller` | admitted now | Complete text/selection/composing value synchronisation. |
| `focusNode` | admitted now, partial `FocusNode` surface | Commands and observes genuine native focus. |
| `decoration` | admitted now, scoped native subset | Admits single-line and multiline `hintText`, independent `hintStyle`, explicit fill, native content insets, and none/underline/outline borders with enabled/focused/disabled resolution. Multiline iOS uses a non-interactive placeholder label owned by the genuine `UITextView`. The complete subset is audited below. |
| `keyboardType` | admitted now | Complete `TextInputType` values and numeric options map to native keyboard/input flags. |
| `textInputAction` | admitted now with native action mapping | Android provides native Next/Previous IME labels. UIKit provides Next but no Previous return-key style, so iOS uses its neutral return-key appearance for `previous`; the submitted semantic action still performs deterministic reverse traversal. Other platform-only labels use the closest existing host mapping and do not invent custom keyboard UI. |
| `textCapitalization` | admitted now | Stable codes follow Flutter order: words 0, sentences 1, characters 2, none 3. |
| `style` | admitted now, existing partial `TextStyle` surface | Native color, size, weight, style, and family. Text metrics participate in Dart-owned intrinsic geometry; compatible style updates retain the editor and do not rewrite text, selection, composing state, or focus. |
| `textAlign` | admitted now, existing partial enum surface | Native left/right/center and resolved start/end. |
| `textDirection` | admitted now | Native semantic/text direction. |
| `readOnly` | admitted now | Delegate/key-listener edit rejection preserves native focus and selection interaction. |
| `autofocus` | admitted now | One mount-time native focus request; not repeated on rebuild. |
| `obscureText` | admitted now | `isSecureTextEntry` / `PasswordTransformationMethod`; multiline is rejected. |
| `autocorrect` | admitted now | Native autocorrection/input flags. |
| `enableSuggestions` | admitted now | Android maps the independent native suggestion flags. On iOS, UIKit ties suggestions to `autocorrect`, matching Flutter 3.47.2, so this setting does not override `autocorrectionType`. No custom suggestion UI is introduced. |
| `maxLines` | admitted now for `null` and every positive integer | `1` selects the single-line native class. With omitted `minLines`, a finite value greater than one reserves a fixed native-line viewport; with explicit `minLines`, it caps content-driven growth. Overflow scrolls inside the platform editor. `null` allows content-driven growth subject to parent constraints. Zero and negative values fail loudly. Crossing the single-line boundary replaces incompatible native identity above the differ. |
| `minLines` | admitted now, experimental | Nullable positive minimum, default null, forwarded by `TextFormField`. Explicit minimum/maximum bounds use existing native intrinsic measurement; equal bounds form a fixed viewport. A minimum greater than a finite maximum fails loudly. Recorded Flutter-oracle tests cover minima 1, 3, and 5 and an unbounded maximum; required cross-platform manual verification remains incomplete. |
| `scrollPadding` | admitted now | Defaults to Flutter's `EdgeInsets.all(20.0)`. Dart supplies descendant geometry and occlusion through a canonical ensure-visible mutation; the native scroll host uses its actual physical offset, preserves an already-visible field, performs the minimum movement when obscured, and may temporarily extend its native end range while the keyboard is present. No offset query or continuous observation is introduced. |
| `onChanged` | admitted now | Fired for native user text changes, after controller update. |
| `onEditingComplete` | admitted now | On submit it runs before `onSubmitted`. When supplied it replaces Natively's default completion behaviour, matching Flutter. Without it, Natively clears composing state and gives up focus for completion actions that have an admitted native-first mapping. |
| `onSubmitted` | admitted now | Receives the strictly decoded length-prefixed UTF-8 submit payload after custom/default editing-complete handling. |
| `enabled` | admitted now | Native enabled/user-interaction state. A disabled field cannot accept a Dart-originated focus request, and disabling a focused field clears Natively's requested/observed focus. |
| `selectAllOnFocus` | admitted now | `selectAll(_:)` / `setSelectAllOnFocus`. |
| `enableInteractiveSelection`, `selectionEnabled` | not admitted for editable `TextField` | Neither `UITextField` nor Android `EditText` exposes a symmetric switch that disables selection interaction while preserving the admitted native editing/focus contract. Natively keeps native editable-selection behaviour authoritative rather than intercepting gestures. |
| `onTap` | admitted now | Existing native tap event path; does not replace native editing gestures. |
| `canRequestFocus` | admitted now | Gates Dart-originated focus requests; changing it to false clears an existing focus request/focus on the attached native editor. |
| `groupId`, `undoController`, `statesController`, `restorationId` | deferred to Phase 15 state/restoration systems | Native grouping/undo and restoration exist, but Natively lacks the owning public state/restoration contracts. |
| `expands` | deferred to editable intrinsic-layout completion | Filling the parent's height independently of line bounds still needs its own native sizing/constraint verification. |
| `maxLength`, `maxLengthEnforcement`, static `TextField.noMaxLength` | admitted now, experimental editing semantics | Grapheme-aware Dart limiting follows the pinned formatter oracle. Null/-1 disable enforcement; no counter UI is admitted. |
| `inputFormatters` | admitted now, experimental | Ordered complete-value transformations on native text edits and composition commits; programmatic controller updates bypass formatting. ADR-0022 prevents accepted-edit replay. |
| `autofillHints` | admitted now, scoped hint subset | Null disables autofill; an empty iterable enables platform inference; admitted hints map to `UITextContentType` and Android autofill hints. A field registers with the nearest `AutofillGroup` without replacing its native editor. The complete hint subset is audited below. |
| `keyboardAppearance` | not admitted | Android has no equivalent per-editor light/dark keyboard contract. |
| `smartDashesType`, `smartQuotesType` | not admitted | UIKit exposes independent traits; Android does not expose equivalent independent native switches. |
| `strutStyle`, `textAlignVertical` | not admitted | Flutter paragraph/render-object geometry has no proven native editor parity. |
| deprecated `toolbarOptions`, `selectionControls`, `contextMenuBuilder` | not admitted | Natively deliberately preserves native edit menus and selection controls. |
| `showCursor`, `obscuringCharacter`, `cursorWidth`, `cursorHeight`, `cursorRadius`, `cursorOpacityAnimates`, `cursorColor`, `cursorErrorColor` | not admitted | Flutter-owned caret/masking painting knobs would require custom native-editor rendering; platform cursor and secure glyphs remain authoritative. |
| `selectionHeightStyle`, `selectionWidthStyle`, `magnifierConfiguration` | not admitted | Flutter selection-paint/magnifier configuration is not a native editor property. |
| `ignorePointers`, `dragStartBehavior`, `onTapAlwaysCalled`, `onTapOutside`, `onTapUpOutside`, `mouseCursor` | not admitted | These depend on Flutter pointer routing, gesture arena, mouse tracking, or tap-region semantics. |
| `buildCounter` | not admitted | A Flutter widget-builder counter is part of Material rendering, not the native editor. |
| `scrollController`, `scrollPhysics`, `clipBehavior` | not admitted | Flutter editor-internal scrolling/painting abstractions do not map to Natively's native editor without a competing scrolling model. Surrounding-scroll visibility is handled separately by the admitted `scrollPadding` contract. |
| `onAppPrivateCommand` | not admitted | Android-specific Flutter text-input channel command with no symmetric native public contract. |
| `contentInsertionConfiguration` | deferred to a native content-insertion subsystem | Both platforms have native rich-content insertion hooks; no Natively model/lifecycle exists yet. |
| deprecated `scribbleEnabled`, `stylusHandwritingEnabled` | not admitted | Platform handwriting remains native and is not normalized behind Flutter's renderer-facing switches. |
| `enableIMEPersonalizedLearning`, `enableInlinePrediction` | not admitted | No complete symmetric per-control native contract exists across the supported platforms. |
| `spellCheckConfiguration` | deferred to a native spell-check subsystem | Native spell services exist; Natively has no public results/configuration model. |
| `hintLocales` | deferred to the locale/text-input subsystem | Requires the public locale model and verified host mappings. |

### Editing/focus support types

| Type/member surface | Classification | Natively decision |
| --- | --- | --- |
| `Listenable`: `addListener`, `removeListener`; `ValueListenable.value`; `ChangeNotifier`: `hasListeners`, `addListener`, `removeListener`, `notifyListeners`, `dispose`; `ValueNotifier`: constructor, `value`, `toString` | admitted now | Foundation notification primitives used by controllers/focus. Duplicate listener registration/removal follows Flutter semantics. Natively additionally exposes `isDisposed` for its framework lifecycle. |
| `Listenable.merge`, `ChangeNotifier.debugAssertNotDisposed`, `ChangeNotifier.maybeDispatchObjectCreation` | not admitted | These are Flutter composition/debug-memory instrumentation facilities rather than Phase 13 text-input semantics; Natively does not pretend to provide Flutter allocation instrumentation. |
| `TextInputType`: `text`, `multiline`, `number`, `numberWithOptions(signed, decimal)`, `phone`, `datetime`, `emailAddress`, `url`, `visiblePassword`, `name`, `streetAddress`, `none`, `webSearch`, `twitter`, `values`, `index`, `signed`, `decimal`, equality/hash, `toString` | admitted now | Class-like Flutter shape and genuine native keyboard/InputType mappings. `toJson` is not admitted because Natively uses the binary mutation ABI rather than Flutter's platform-channel JSON contract. |
| `TextInputAction`: `none`, `unspecified`, `done`, `go`, `search`, `send`, `next`, `previous`, `continueAction`, `join`, `route`, `emergencyCall`, `newline` | admitted now with native action mapping | Complete enum. Default `next`/`previous` submission traverses mounted text editors in logical preorder with closed-loop edge behavior, skipping disabled, removed/unmounted, and widget- or node-level `canRequestFocus == false` fields. It transfers before `onSubmitted` without recreating editors or changing selection. iOS `previous` has a neutral key appearance because UIKit has no Previous return-key style. |
| `TextCapitalization`: `words`, `sentences`, `characters`, `none` | admitted now | Exact pinned order and native traits/flags. |
| `SmartDashesType`, `SmartQuotesType` | not admitted | Removed from the public Phase 13 API because Android lacks independent native switches. |
| `TextRange`: constructors, `empty`, `start`, `end`, `isValid`, `isCollapsed`, `isNormalized`, slicing, equality/hash, `toString` | admitted now | UTF-16 offsets. |
| `TextPosition`: `offset`, `affinity`, equality/hash, `toString` | admitted now | UTF-16 offset; affinity is retained in Dart. |
| `TextSelection`: constructors, base/extent offsets and positions, affinity, directionality, `copyWith`, `expandTo`, `extendTo`, equality/hash, `toString` | admitted now | Native editors report normalized platform selection; Dart retains the complete value surface for programmatic state. |
| `TextEditingValue`: constructor, `empty`, text/selection/composing, `copyWith`, `isComposingRangeValid`, `replaced`, equality/hash, `toString` | admitted now | Complete editing state transported with validated UTF-16 ranges. `fromJSON`/`toJSON` are Flutter channel plumbing and not exposed. |
| `TextEditingController`: constructors, `value`, `text`, `selection`, `clear`, `clearComposing`, listeners/dispose | admitted now | Selection changes outside composing clear composition. `buildTextSpan` is not admitted because Natively does not render an editor in Dart. |
| `FocusNode`: `debugLabel`, `canRequestFocus`, `hasFocus`, `hasPrimaryFocus`, zero-argument `requestFocus`, `unfocus`, listeners/dispose | admitted now | Narrow native-focus token bound to genuine first-responder/View focus. |
| `FocusNode` constructor/member remainder: deprecated `onKey`, `onKeyEvent`, `skipTraversal`, `descendantsAreFocusable`, `descendantsAreTraversable`, `context`, `parent`, `children`, `traversalChildren`, `descendants`, `traversalDescendants`, `ancestors`, `highlightMode`, `nearestScope`, `enclosingScope`, `size`, `offset`, `rect`, `consumeKeyboardToken`, `attach`, `requestFocus(FocusNode?)`, `nextFocus`, `previousFocus`, `focusInDirection` | deferred to a general focus/traversal subsystem | These describe Flutter's public focus tree, key-event routing, configurable traversal policy, and render-object geometry. Phase 13 admits only internal logical-order `TextInputAction.next`/`previous` traversal for mounted text editors; it does not claim this larger public surface. |
| `Brightness` | not introduced by Phase 13 | The partial implementation added it solely for unsupported `keyboardAppearance`; both were removed. |

### `InputDecoration`

| Flutter parameter/property | Classification | Natively decision |
| --- | --- | --- |
| `hintText` | admitted now for single-line and multiline input, experimental | Uses `UITextField.placeholder`, Android `EditText.hint`, or an owned non-interactive `UILabel` inside the iOS multiline editor. The multiline label follows text-container insets and is hidden for non-empty text; it is not editable content or a replacement editor. |
| `hintStyle` | admitted now, existing partial `TextStyle` surface | Color, size, weight, style, and family map independently to an attributed iOS placeholder and an Android styled hint. It does not inherit `TextField.style`. |
| `filled` | admitted now with explicit-color constraint | `true` enables native fill; null/false leaves it absent. Theme-derived Material fill defaults are not admitted, so `true` without `fillColor` fails loudly. |
| `fillColor` | admitted now when `filled == true` | Reuses the canonical native decoration background property. It is ignored when filling is disabled, matching Flutter's container-fill gate. |
| `contentPadding` | admitted now | Non-negative resolved `EdgeInsetsGeometry` participates in Dart-owned intrinsic height and maps directly to the retained editor's native content inset (`UITextField` rect overrides, `UITextView.textContainerInset`, or `EditText.setPadding`). For an outlined Material 3 field with omitted padding, Natively publishes Flutter's observable 16px text inset and 56px minimum height. A compatible padding update may relayout the existing node, but never replaces the editor or rewrites editing/focus state. |
| `isCollapsed` | admitted now | `true` removes the ordinary decorated-field minimum height and resolves omitted `contentPadding` to zero. Explicit padding remains authoritative. |
| `suffixIcon` | admitted now, experimental bounded composition (ADR-0022 amendment, 2026-11-07) | Ordinary widget at the logical trailing end inside shared native decoration; default minimum allocation 48, parent constrained. Retained native editor and accessory occupy disjoint Row allocations. Clearing retains the editor identity/controller/focus. No automatic Material IconTheme, suffixIconColor/constraints, floating label or accessory animation. Explicitly style the supplied widget. |
| `prefixIcon`, `prefix`, `suffix` | not admitted | No approved symmetric native decoration composition for these slots. Non-null values fail loudly; suffixIcon admission does not implicitly admit the other slots. |
| `border`, `enabledBorder`, `focusedBorder`, `disabledBorder` | admitted now | Resolution is disabled border when disabled, otherwise focused border when focused, otherwise enabled border; a missing state border falls back to `border`. On Android without suffixIcon, final omission preserves the current native EditText background/state tint; iOS and shared suffixIcon decoration retain the default `UnderlineInputBorder` (ADR-0021 amendment, 2026-11-19). Explicit black and none remain overrides; clearing restores the current native default. Native focus drives the focused state. |
| `errorBorder`, `focusedErrorBorder` | not admitted | Error content/state is not admitted, so no honest error-border state exists. |
| `icon`, `iconColor`, `label`, `labelText`, `labelStyle`, `floatingLabelStyle`, `helper`, `helperText`, `helperStyle`, `helperMaxLines`, `hint`, `hintTextDirection`, `hintMaxLines`, `hintFadeDuration`, `maintainHintHeight`, `maintainHintSize`, `maintainLabelSize`, `error`, `errorText`, `errorStyle`, `errorMaxLines`, `floatingLabelBehavior`, `floatingLabelAlignment`, `isDense`, `prefixIconConstraints`, `prefixText`, `prefixStyle`, `prefixIconColor`, `suffixText`, `suffixStyle`, `suffixIconColor`, `suffixIconConstraints`, `counter`, `counterText`, `counterStyle`, `focusColor`, `hoverColor`, `enabled`, `semanticCounterText`, `alignLabelWithHint`, `constraints`, `visualDensity` | not admitted | These require Flutter's Material decorator layout/theme/widget-state system or have no complete symmetric native-control mapping in this phase. |

`InputDecoration.collapsed` is admitted for the supported `hintText`,
`hintStyle`, fill, fill-color, and border subset. `copyWith`, `applyDefaults`,
`copyWithDefaults`, Material diagnostics, state-style resolution, and theme
merging are not admitted. Natively does not claim complete Material
`InputDecoration` parity.

### `InputBorder`, `UnderlineInputBorder`, and `OutlineInputBorder`

| Flutter member | Classification | Natively decision |
| --- | --- | --- |
| `InputBorder({borderSide})`, `borderSide`, `isOutline`, `copyWith`, `InputBorder.none` | admitted now | Immutable native-decoration descriptors. `none` removes the border without replacing the editor. |
| `UnderlineInputBorder({borderSide, borderRadius})`, `borderRadius`, `copyWith` | admitted now | The side maps to the native bottom border; the radius shapes the native fill/container. Flutter 3.47.2 defaults are preserved. |
| `OutlineInputBorder({borderSide, borderRadius})`, `borderRadius`, `copyWith` | admitted now | Maps to a native four-sided outline and container radius. Circular per-corner radii are required, matching Flutter's contract; Flutter 3.47.2 defaults are preserved. |
| `OutlineInputBorder.gapPadding` | not admitted | It exists only to paint a floating-label gap, while labels and Flutter-owned border painting are not admitted. |
| inherited `ShapeBorder` APIs, `dimensions`, `scale`, interpolation, paths, interior painting, and `paint` | not admitted | Natively sends immutable decoration values to retained native controls; it does not expose Flutter canvas/path painting machinery. |

Border, fill, editable-text style, and placeholder-style changes are canonical
property diffs, while padding and widget-slot changes use normal layout and
reconciliation. None creates a second editor or changes
`NativeNodeId`, or emit text/selection/composing commands unless that editing
state itself changed.

### `Form`, `FormField<T>`, and state APIs

| Flutter member | Classification | Natively decision |
| --- | --- | --- |
| `Form`: `key`, `child`, `onChanged`, nullable `autovalidateMode`, `of`, `maybeOf` | admitted now | The nearest inherited form owns deterministic build-order registration. A null mode normalizes to `disabled`. |
| `Form.canPop`, deprecated `onPopInvoked`, `onPopInvokedWithResult`, deprecated `onWillPop` | deferred to Phase 14 navigation | These depend on the route-pop contract and are not simulated by the form layer. |
| `FormState`: `fields`, `save`, `reset`, `clearError`, `validate`, `validateGranularly` | admitted now | Operations traverse currently registered fields in deterministic order. Dynamic removal unregisters a field; reinsertion appends it. Explicit validation includes disabled fields, while autovalidation skips them. |
| `FormField<T>`: `key`, `builder`, `onSaved`, `onReset`, `forceErrorText`, `validator`, `errorBuilder`, `initialValue`, `enabled`, nullable `autovalidateMode` | admitted now | Value, validation, forced-error, save, reset, and error-builder semantics are framework owned. |
| `FormField.restorationId` and restoration members | deferred to Phase 15 state/restoration systems | No restoration bucket/manager contract is admitted yet. |
| `FormFieldState<T>`: `value`, `errorText`, `hasError`, `hasInteractedByUser`, `isValid`, `save`, `reset`, `clearError`, `validate`, `didChange`, `setValue` | admitted now | Compatible updates preserve the state object and current value. `clearError` preserves the value and clears the interaction flag. |
| `AutovalidateMode.disabled`, `always`, `onUserInteraction`, `onUserInteractionIfError` | admitted now | Form-level `onUserInteractionIfError` revalidates all enabled fields after interaction while any registered field has an error. |
| `AutovalidateMode.onUnfocus` | not admitted; exposed only to fail loudly | Flutter uses a generic focus tree owned by `FormFieldState`; Natively has only native-editor focus tokens. Selecting this mode throws rather than behaving like another mode. |

### `TextFormField`

`TextFormField` composes exactly one existing `TextField` inside a
`FormField<String>`; it does not introduce a second editor or rendering path.

| Flutter parameter/property | Classification | Natively decision |
| --- | --- | --- |
| `key`, `controller`, `initialValue` | admitted now | Controller and initial value are mutually exclusive. Without a controller, state owns one initialized from `initialValue` or the empty string. Caller-provided controllers are never disposed by the field. |
| `focusNode`, `decoration`, `keyboardType`, `textCapitalization`, `textInputAction`, `style`, `textDirection`, `textAlign`, `autofocus`, `readOnly`, `obscureText`, `autocorrect`, `enableSuggestions`, `maxLines`, `minLines`, `scrollPadding`, `selectAllOnFocus`, `canRequestFocus` | admitted now to the same extent as `TextField` | The wrapper forwards the already-audited native-backed subset without introducing another editor. Compatible updates retain native identity; crossing the single-line boundary follows `TextField` replacement semantics. |
| `onChanged`, `onTap`, `onEditingComplete`, `onFieldSubmitted` | admitted now | Native edits update controller and form state before `onChanged`. Programmatic controller changes update form state and autovalidation but do not invoke `onChanged`. Reset invokes `onChanged` once with the reset value. |
| `onSaved`, `validator`, `forceErrorText`, `errorBuilder`, nullable `enabled`, nullable `autovalidateMode` | admitted now | `enabled` defaults to true and the mode to disabled. Validation errors appear as an accessible text child below the retained editor; this is intentionally not Material `InputDecoration.errorText` rendering. |
| `autofillHints` | admitted now, scoped hint subset | Uses the same null/empty/hint semantics and nearest-group lifecycle as `TextField`. Native autofill arrives over the ordinary edit event path exactly once. |
| `groupId`, `restorationId`, `undoController`, `statesController` | deferred to Phase 15 state/restoration systems | The owning state, restoration, and undo-controller contracts are absent. Autofill grouping is represented only by `AutofillGroup`, not Flutter's editable group object. |
| `strutStyle`, `textAlignVertical`, deprecated `toolbarOptions`, `showCursor`, `obscuringCharacter`, `smartDashesType`, `smartQuotesType`, `keyboardAppearance`, cursor styling, selection styling/controls, context menu, magnifier, pointer/gesture/mouse parameters | not admitted | These have the same native-capability or Flutter-renderer mismatch recorded for `TextField`. |
| `expands` | deferred to editable intrinsic-layout completion | No second layout implementation is introduced by the form wrapper. |
| `maxLength`, `maxLengthEnforcement`, `inputFormatters` | admitted now, experimental | Forwarded to the same TextField pipeline; validation sees the final accepted value. |
| `ignorePointers`, `buildCounter`, `scrollController`, `scrollPhysics`, `clipBehavior` | not admitted | Flutter gesture, counter, and editor-internal scrolling/painting ownership is not reproduced. |
| `enableInteractiveSelection`, `dragStartBehavior`, `onTapAlwaysCalled`, `onTapOutside`, `onTapUpOutside` | not admitted | Native selection and gesture routing remain authoritative. |
| `enableIMEPersonalizedLearning`, `spellCheckConfiguration`, `hintLocales`, `cursorOpacityAnimates`, `scribbleEnabled`, `stylusHandwritingEnabled` | not admitted | No symmetric, tested per-control mapping exists across both native hosts. |
| `contentInsertionConfiguration`, `onAppPrivateCommand` | deferred to dedicated native content-insertion/private-command work | Those protocols are not part of forms or autofill. |

No Flutter 3.47.2 `TextFormField` constructor parameter is left implicitly
classified. Natively deliberately does not add a non-baseline `onReset`
parameter to `TextFormField`; callers can use `FormField<String>` when they need
that callback.

### `AutofillGroup`, context lifecycle, and hints

| Flutter member | Classification | Natively decision |
| --- | --- | --- |
| `AutofillContextAction.commit`, `cancel` | admitted now | A topmost group requests the selected cleanup action on disposal. Nested group disposal does not finish the shared native context. |
| `AutofillGroup`: `key`, `child`, `onDisposeAction`, `of`, `maybeOf` | admitted now | The group retains a stable ID across compatible updates and scopes editor registration. |
| `AutofillGroupState`: `autofillClients`, `register`, `unregister`, `getAutofillClient` | admitted now, scoped client contract | Registration is first-wins by stable editor ID, dynamically tracks mounted fields, and filters clients whose hints are null. Natively's public `AutofillClient` intentionally contains only `autofillId` and `autofillEnabled`. |
| Flutter `AutofillScopeMixin.attach` and `TextInputConnection` plumbing | not admitted | Natively's native-control/event transport already owns attachment; exposing Flutter platform-channel connection objects would duplicate the runtime boundary. |
| `AutofillHints.name`, `username`, `email`, `telephoneNumber`, `password`, `newPassword`, `postalAddress`, `postalCode`, `addressCity`, `addressState`, `countryName`, `givenName`, `familyName`, `streetAddressLine1`, `streetAddressLine2`, `oneTimeCode` | admitted now | Each constant has explicit iOS and Android host mappings. Android applies all supplied hints. Flutter/iOS semantics use the first hint as `UITextContentType`. |
| Remaining Flutter 3.47.2 `AutofillHints` constants | not admitted pending symmetric native mapping proof | This includes `addressCityAndState`, birthday fields, `countryCode`, all credit-card fields, `fullStreetAddress`, `gender`, `impp`, `jobTitle`, `language`, `location`, middle/prefix/suffix/nickname name fields, `newUsername`, `organizationName`, `photo`, extended postal/street levels and line 3, `sublocality`, telephone components, transaction fields, and `url`. Unknown literal hints fail during development instead of being silently passed through. |

On Android API 26+, enabled editors use `IMPORTANT_FOR_AUTOFILL_YES`, receive
the mapped hint array, and the topmost group's action calls
`AutofillManager.commit()` or `cancel()`. On iOS, `textContentType` uses the
first mapped hint. UIKit has no public explicit commit/cancel equivalent, so
group disposal releases Natively registrations and native editor destruction
lets UIKit own context completion; the requested action remains observable in
host diagnostics. Host reset clears editor/group/action references on both
platforms.

No Flutter 3.47.2 `TextField` constructor parameter or Phase 13 support-type
member is left implicitly classified.

September 25 multiline audit update: rechecked the complete `TextField`,
`TextFormField`, and `InputDecoration` constructor lists against the local
Flutter repository's `3.47.2` tag (not its checked-out 3.44.8 SDK). The
classifications above describe the current experimental implementation, not
Phase 13 completion. The focused Dart suites pass; Android manual interaction
and iOS large-paste/selection-handle dragging remain unverified. See
`docs/tasks/multiline_editor_correctness.md` for test scope and broader UIKit
suite failures. UIKit's single-line newline-to-space normalization is an
explicitly accepted platform difference; Android is not forced to emulate it.

Intentional deviations:

- Natively exposes only properties that survive the native-capability gate; constructor shape is therefore a deliberate partial Flutter surface rather than a claim of complete source compatibility.
- Platform-native selection highlight colours, handles, magnifiers, and context menus are preserved rather than normalised across iOS and Android.
- `SelectionArea`, `SelectableRegion`, and `WidgetSpan` remain not admitted unless a future capability audit proves a genuine native path.


## Formatter API audit (Flutter 3.47.2, 2026-09-25)

The complete public surface and intentional deviations are recorded in
[the formatter task audit](tasks/text_input_formatters.md#formatter-public-surface-admission-plan).
Base constructor, withFunction, formatEditUpdate, filtering constructors,
properties and static helpers, length limiter constructor/properties/truncate,
and all MaxLengthEnforcement values are admitted experimentally. The optional
TargetPlatform override on getDefaultMaxLengthEnforcement is deferred to ambient
platform configuration; the zero-argument actual-platform helper is admitted.
No unlisted TextField/TextFormField constructor parameter changes classification.
Invalid length values fail validation; the reusable limiter also rejects them
in release mode with ArgumentError. Counter presentation remains out of scope.


## Phase 15A approved implementation contract — Stage 1 accepted experimentally

Approval: explicit project owner, 2026-10-09. The complete pinned Flutter
3.47.2 / Dart 3.13.2 inventory and intentional deviations are in
[Phase 15A Sections 3 and 7](tasks/phase_15a_theme_foundation_preimplementation.md).
Approved: NativeTheme(key,data,child), NativeThemeData(brightness,
backgroundColor,accentColor,textStyle), copy/equality and four granular lookups;
ThemeMode(system,light,dark), Brightness(dark,light); NativeApp/home and router
constructors gain theme,darkTheme,themeMode. MediaQuery gains platformBrightness,
highContrast,disableAnimations constructor/copy fields and Of/maybeOf helpers.
Existing fields and transforms retain their contracts. The finite Stage 1 matrix
has passed across its designated Dart, UIKit and Android layers; the implemented
subset is recorded as experimental in [SUPPORTED_SURFACE](SUPPORTED_SURFACE.md).
Exact evidence and limits are recorded in [Section 11](tasks/phase_15a_theme_foundation_preimplementation.md#11-stage-1-implementation-and-acceptance--2026-10-09).

This native slice uses explicit builder consumption and existing native properties.
No Material Theme/ThemeData alias, DefaultTextStyle/TextStyle.inherit, automatic
text inheritance, OS-global appearance override, animation or shape/component
catalogue is admitted. Scalar typography remains an intentional documented
Android nonlinear/iOS reference-font deviation. Constructor defaults, fallback,
local replacement and null removal follow the approved task contract.


## Phase 15B approved bounded contract — first slice complete

Owner approval on 2026-10-09 admits implementation of the exact six-argument
Scaffold constructor and deliberate generic-slot policies in
[Sections 3–5](tasks/phase_15b_scaffold_preimplementation.md). The full pinned
constructor/public-member inventory remains the admission audit; omitted members
are classified there, not silently ignored. The first slice is implemented in
Dart. The continuation fixes the reproduced iOS keyboard/range defects and the
independently reproduced Android range defect. Android genuine manual return
passes on the owner-selected Pixel 10 Pro/API 37. The subsequent owner-approved
Android clipped-content viewport and settled-route flush corrections close the
remaining geometry/hide failures on Pixel 9 Pro/API 36: seven affected unit tests
and one overall public-demo instrumentation test pass. See
[final first-slice evidence](tasks/phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction).
The exact six-entry experimental constructor is promoted in SUPPORTED_SURFACE;
all Stage 2/Phase 15 are not complete. Earlier failed results remain historical.

The owner also explicitly approves the mechanical names `Theme` and `ThemeData`
(previously NativeTheme / NativeThemeData). This supersedes the earlier instruction
to retain NativeThemeData. No old-name aliases, Material defaults, new parameters,
interpolation or automatic text-style inheritance are added. The original Stage 1
record above describes historical names/evidence; its native token/inheritance
contract is unchanged. Affected analysis and selection/bootstrap/theme regressions
verify active callers without repeating the Stage 1 native acceptance programme.

The subsequent explicit owner naming direction keeps Flutter-facing names even
where behaviour differs: `Scaffold.appBar` and `Scaffold.bottomNavigationBar`
replace the earlier `topBar` / `bottomBar` names without aliases. The pinned
3.47.2 constructor was rechecked at Flutter commit
`d3b14c876900e553bc736ca19295fc09e3853e8e` (Scaffold source blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`). `appBar` intentionally admits
`Widget?`, rather than Flutter's `PreferredSizeWidget?`; both slots remain generic
application widgets. The existing complete constructor/member inventory in the
task record still classifies every omitted member. The approved generic bottom
slot keyboard policy was a documented deviation at that checkpoint, superseded
by the approved 2026-10-11 correction below. These names do not admit
Material defaults, native bars, tabs or navigation ownership.

Before promotion, the complete pinned constructor/member inventory in Section 3
was rechecked against `git show 3.47.2:packages/flutter/lib/src/material/scaffold.dart`.
Every omitted parameter and relevant public member retains its recorded
deferred/not-admitted classification. The correction adds no public parameters,
changes no default and adds no Material compatibility promise. The generic slot,
stateless/no ScaffoldState and native/token-default deviations remain explicit.


## Phase 15C approved bounded contract — floating slot complete

Owner approval on 2026-10-10 admits exactly `Widget? floatingActionButton = null`
and its matching final property on the existing experimental Scaffold. The other
six constructor entries/defaults remain unchanged. The complete 28-argument and
relevant-public-member inventory was rechecked against Flutter 3.47.2 / Dart
3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. Only the nullable floating slot changes
from deferred to admitted experimentally; no supporting location/animator or
ScaffoldState type is added. See [the audit and acceptance](tasks/phase_15c_floating_action_preimplementation.md).

Four independently generated pinned Flutter no-IME fixtures verify the shared
basic trailing placement with/without bars in LTR/RTL. Intentional deviations:
generic native content; fixed 16-pixel placement inside Natively's allocated body;
existing residual-safe-area and resize policies; no Material overlay coordination,
FAB styling/Hero/docking or implicit entrance/exit/move animation. Interior-body
content avoidance is deferred. This is not full Material `endFloat` compatibility.
All other constructor/public-member classifications remain as recorded in the
15B inventory and 15C audit. Deterministic checks and both genuine public-runtime
native flows pass before experimental-surface documentation is updated; Stage 2
and Phase 15 are not complete.

## Phase 15D approved bounded contract — top extension complete

Owner approval admits exactly `bool extendBodyBehindAppBar = false` and its
matching final property on the existing experimental Scaffold. The other seven
constructor entries retain their types/defaults. The complete 28-entry upstream
constructor, corresponding properties, relevant Scaffold static members and
ScaffoldState getters/imperative methods were rechecked at Flutter **3.47.2 /
Dart 3.13.2**, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. The
[complete 15D inventory](tasks/phase_15d_body_extension_preimplementation.md#4-proposed-public-contract-and-pinned-flutter-audit)
supersedes only top extension's earlier deferral; all other 15B/15C classifications
remain. No unaudited constructor entry or new ScaffoldState API is admitted.

Shared semantics: false/default and no-appBar preserve preceding geometry; true
extends the body under the appBar and supplies current measured top padding to
body media consumers. Four retained independent pinned no-IME oracle cases,
17 extension checks, affected regressions and the accepted ADR-0035 eight-family
tests establish the bounded Dart contract. Independent iOS and complete Android
public-runtime flows verify actual top hit ordering, full keyboards, smaller-route
geometry, hide propagation and retained native objects before experimental
promotion. [Final acceptance](tasks/phase_15d_body_extension_preimplementation.md#12-approved-android-test-input-correction-and-final-acceptance--2026-10-10)
preserves the earlier failed attempts and the narrow approved Android input fix.

Intentional deviations remain: stateless Scaffold, generic `Widget? appBar`
instead of PreferredSizeWidget, actual measured generic slot/safe padding,
native controls/token defaults, optional-media geometry-only composition,
the then-current generic bottom slot above the IME when resizing (superseded
by the 2026-10-11 correction below), and fixed generic floating
placement. No native chrome, Material banners/overlays, bottom extension or
implicit FAB motion is added. Root NATE v3/192 bytes, route NATE v2/176 bytes and
mutation v5 are unchanged. Only the approved top-extension slice is complete
experimentally; Stage 2 and Phase 15 remain incomplete.

## Approved generic bottom-slot spacing revision — 2026-10-10

Owner approval revises the existing experimental `Scaffold.bottomNavigationBar`
composition: no implicit bottom/side SafeArea; child media removes only top
padding, retaining bottom/side fields; actual supplied child height is measured.
Explicit `SafeArea(top: false, child: ...)` contributes its own height once.
Body bottom-media removal remains based on slot presence, including D=0.
Constructor types, defaults, eight admitted entries and every deferred/not-admitted
entry in the complete pinned 28-entry [15D audit](tasks/phase_15d_body_extension_preimplementation.md#4-proposed-public-contract-and-pinned-flutter-audit)
remain unchanged. No new member, alias or ScaffoldState contract is added.

Flutter API verified: the complete existing constructor/public-member inventory,
and generic bottom-slot composition/media at Flutter **3.47.2 / Dart 3.13.2**,
framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. Six independently generated
[pinned fixtures](../tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json),
72 affected Dart tests and genuine iOS/Android public-runtime comparisons pass.
See [measured acceptance](tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10).

Intentional deviations remain: generic Widget appBar with top/side safe handling,
the then-current generic bottom slot above the keyboard and resize-false media
transforms (both superseded by the 2026-10-11 correction below), native
typography/token defaults, stateless Scaffold and fixed floating
placement. Compare slot height minus independently measured child height, not
cross-runtime font pixels. No native chrome, bottom body extension or implicit
motion is admitted. [ADR-0036](adr/0036-ios-keyboard-following-geometry.md) is a
Proposed keyboard-motion design only, blocked on native lifecycle/route timing.

## Approved bottom-navigation keyboard-policy completion — 2026-10-11

The owner-approved correction completes the existing experimental Scaffold
keyboard contract: bottomNavigationBar stays at local [H−D,H] and can be covered
by the real IME; the resized body ends at `max(0,H−max(K,D))`, K being the local
bottom viewInset only when effective resize is true. Keyboard obstruction and
bar height are excluded once. Bottom child media removes only top padding,
retains bottom/side fields and restores bottom padding from viewPadding when
resize=false and bottom viewInset is positive. Only explicit SafeArea contributes
safe height to D. No public member/default/export is changed.

Flutter API verified: the complete 28-entry constructor, corresponding public
properties, static members and ScaffoldState surface in the retained
[full audit](tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#6-complete-public-surface-decision)
against **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`, plus actual bottom layout/media and
endFloat contracts. Eight constructor entries remain admitted experimentally;
every other constructor/public-member admission, deferral and exclusion remains.

[Final acceptance](tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11)
retains 93 distinct deterministic passes, the independent 16-case pinned oracle
and paired iOS public/native inspection. The required Android public root/sheet
flow passes one test on Pixel 9 Pro/API 36. An additional eight-state public
comparison (bare/explicit SafeArea × hidden/full IME × resize true/false) passes
on both actual runtimes, using independent rectangles and root/bar media.
No completed programme is rerun or pixel typography equality claimed.

Intentional deviations retained: generic `Widget? appBar` with top/side safe
handling, native controls/typography/token defaults, stateless Scaffold,
optional-media composition and fixed 16-pixel generic action placement inside
its residual-safe body pocket. Flutter endFloat's minimum view-padding rule
differs for null/short bars; this remains outside the admitted generic action
contract. No Material styling/motion, native chrome, overlays, bottom extension
or ScaffoldState semantics are added. ADR-0036 remains Proposed/BLOCKED;
pending Phase 15E requires separate revision and approval. ABI/owners unchanged.

## Phase 15E approved bottom body extension complete — 2026-10-11

Owner approval admits exactly `bool extendBody = false` and its matching final
property on the existing experimental Scaffold. Its complete public constructor
now has nine entries: `key`, `body`, `appBar`, `bottomNavigationBar`,
`floatingActionButton`, `backgroundColor`, `resizeToAvoidBottomInset`,
`extendBodyBehindAppBar` and `extendBody`. Existing types/defaults remain;
both extension flags default false, nullable fields default null and effective
resize defaults true. No additional member, alias, export or ScaffoldState API.

Flutter API verified: all **28** pinned constructor entries and matching
properties, relevant static members and ScaffoldState public surface, plus
`_BodyBuilder`, `_BodyBoxConstraints`, measured layout and bottom-media guard.
Flutter baseline: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. The
[complete inventory](tasks/phase_15e_bottom_body_extension_preimplementation.md#3-pinned-flutter-api-audit-and-semantic-precedent)
classifies every entry. This completion supersedes only earlier `extendBody`
deferral; every other admission, deferral and exclusion remains unchanged.

Shared bounded semantics: current finite local H and measured bar height D own
geometry; `K = effectiveResize ? localViewInsets.bottom : 0` and
`E=max(0,H-max(K,D))`. True extends behind a present bottom bar only when
`K<=D`; `K>D` suppresses extension. The bar stays [H-D,H] without implicit
SafeArea. Body media uses `max(residualPadding.bottom, admittedExtension ? D : 0)`
after existing per-slot padding/resize-inset transforms; independent P/V/I are
not reconstructed. Both flags compose, with measured top synthesis unchanged.
The floating action receives unsynthesised bottom media and retains its separate
unextended E pocket; the body flag cannot move it. Explicit SafeArea and automatic
scroll padding remain distinct consumers. Retained const dependencies complete
through existing ADR-0035 before layout/materialisation and one canonical commit.

The iOS 26+ standalone UIKit bar adds a native presentation exception to
unextended body geometry. Its eligible primary scroll body fills the
viewport behind the floating bar and retains the measured resting
clearance. Ordinary Natively page bodies also consume residual system safe
area. A bounded static body is inset by its Scaffold or bare route content
outlet. A directly owned nonautomatic scroll uses additive content padding
and consumes the corresponding descendant media padding. This is an
intentional deviation from Flutter's ordinary `Scaffold` body, which
leaves those unconsumed edges to the app. Constructor values and the complete
pinned Scaffold inventory above keep their existing classifications. Explicit
`extendBody` behavior continues to follow the existing subset.
[Standalone viewport check](tasks/phase_15_ios_standalone_tab_overlay.md).

[Final evidence](tasks/phase_15e_evidence/README.md) retains **211 distinct Dart
passes**, six additional pinned oracle captures plus the unchanged keyboard
oracle, and the complete paired iOS public/native flow. The unchanged Android
public method passes **1 test / 0 failures / 28.289 seconds** on one independently
checked Pixel 9 Pro/API 36 control, with all 17 checkpoints, full software keyboard,
clipped route-local sheet geometry, genuine input, hide/restoration and native
identity assertions. These prior Dart/oracle/iOS programmes were not rerun for
Android completion. Later unrelated system-app instability remains documented;
physical-device/all-version coverage is not claimed.

Intentional deviations: stateless optional Scaffold; generic `Widget? appBar`
with existing safe handling rather than PreferredSizeWidget/Material chrome;
native controls, typography and token defaults; finite tight structural layout
and diagnosed shortage; optional-media geometry without invented inherited data;
fixed residual-safe 16-logical-pixel action placement rather than full Material
endFloat/Hero/motion; existing interior bar/action focus-occlusion limitations.
No native chrome, configurable floating placement, footer/overlay catalogue,
keyboard animation or ScaffoldState semantics is admitted. ADR-0036 remains
Proposed/BLOCKED; root NATE v3/192 bytes, route v2/176 bytes and mutation v5 remain.
Only the approved experimental bottom-extension slice is complete; Stage 2 and
Phase 15 remain incomplete.

## Approved native Button label/disabled correction — 2026-10-11

The owner-approved experimental Natively-specific constructor is
`const Button({Key? key, required String label, required void Function()? onPressed})`.
All three entries and corresponding fields are audited. `title` is removed
without an alias; null `onPressed` disables the retained native control and
removes its event registration. Re-enabling registers the current callback.
Public label maps to the unchanged native `title` property. No public enabled
getter/parameter, Widget child, style, intrinsic sizing or additional API.

Flutter API verified: the [complete pinned button-family inventory](tasks/stage_2_button_variants_appbar_dependency_review.md#3-complete-pinned-flutter-button-family-api-audit),
including all ten text-family and four IconButton constructors, their inherited
members, ButtonStyleButton and style/state contracts; nullable callbacks
rechecked in actual source. Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. No Flutter family is admitted by this
Button correction. Earlier historical Button `title` recommendations are
superseded by the explicit rename approval; their remaining decisions stand.

[Completion evidence](tasks/stage_2_button_label_disabled_preimplementation.md)
records 15 distinct focused Dart cases, two host cases per platform, six ABI
golden cases, and one shared public Counter flow per platform (paired iOS
mounted/external tests and API 36 Android instrumentation). Genuine disabled
touch suppression, current callback, native label/accessibility, retained
identities and removal cleanup pass with one larger-text configuration each.
Active callers are migrated; historical evidence remains frozen.

Intentional deviations: Natively's label is a String, not the Widget content of
Flutter's button families. Existing system UIKit/framework Android factories,
appearance and finite-tight sizing remain. No Material family/styles, native
child hosting, Flutter focus integration or full Dynamic Type Button typography
is promised. AppBar and Widget-child variants remain blocked separately;
ADR-0036 remains Proposed/BLOCKED. No ABI, navigation or layout owner changes.

## Experimental filled, outlined and elevated label buttons

The pinned Flutter 3.47.2 / Dart 3.13.2 revision
`d3b14c876900e553bc736ca19295fc09e3853e8e` supplies the constructors,
`styleFrom` methods, `ButtonStyleButton` members and each component theme.
The native profile contract is recorded in
[ADR-0037](adr/0037-button-content-projection-and-native-fitting.md#filled-tonal-outlined-and-elevated-label-controls).

| Pinned entry group | Natively classification |
| --- | --- |
| `FilledButton`, `FilledButton.tonal`, `OutlinedButton`, `ElevatedButton` | All common constructor entries admitted, including `key`, required nullable `onPressed`, `onLongPress`, `onHover`, `onFocusChange`, `style`, `focusNode`, `autofocus`, `clipBehavior`, `statesController`, and required `child`. Child content uses the existing projected native title contract. |
| `FilledButton.icon`, `FilledButton.tonalIcon`, `OutlinedButton.icon`, `ElevatedButton.icon` | Same shared entries, with optional `icon` and `iconAlignment` and required `label` replacing `child`. Null icon keeps the label directly. A visible icon must be native-representable. |
| Inherited `enabled`, `tooltip`, `isSemanticButton`, deprecated base `iconAlignment` | `enabled` is the callback OR. Tooltip remains deferred to the label-button tooltip subsystem. These Flutter constructors do not admit a semantic-role argument. The native role is automatic. Per-icon alignment uses the icon constructor or style, while the deprecated base parameter is not admitted. |
| Flutter base `ButtonStyleButton`, `createState`, `defaultStyleOf`, `themeStyleOf`, `allOrNull`, `defaultColor`, `scaledPadding`, diagnostics | Flutter rendering and auxiliary Material internals are not admitted. The configured native label owner handles projection and fitting. |
| `styleFrom` admitted | `foregroundColor`, `backgroundColor`, `disabledForegroundColor`, `disabledBackgroundColor`, `overlayColor`, `textStyle`, `padding`, `minimumSize`, `fixedSize`, `maximumSize`, `alignment`, `iconColor`, `disabledIconColor`, `iconSize`, `iconAlignment`, `side`, `shape` (iOS), `visualDensity`, `tapTargetSize`, `enableFeedback`. |
| `styleFrom` deferred | `elevation` and enabled/disabled mouse cursors require distinct native state or pointer contracts. A stock ElevatedButton supplies native elevation independently. |
| `styleFrom` not admitted | `shadowColor`, `surfaceTintColor`, `animationDuration`, `splashFactory`, `backgroundBuilder`, `foregroundBuilder`. Stock variants retain their native paint and feedback. |
| Component `Theme` and `ThemeData` | The scoped theme constructors (`key`, `data`, `child`), `data`, aspect lookup `of`, style data constructors, `style`, equality/hash and notifications are admitted. Flutter `InheritedTheme.wrap`, style interpolation `lerp` and Flutter diagnostic methods are outside this contract. `ThemeData` takes the three component data objects and supports equality and `copyWith`. |

The `ios` extension can override the native appearance in ordinary placement.
Android uses the pinned Expressive variant and its current drawable state.
On iOS, OutlinedButton and ElevatedButton both use UIKit’s bordered
configuration, including its stock stroke and shadow. Native fitting, insets,
rendering and feedback are separate from the Flutter oracle. No additional
toolbar placement or arbitrary child layout is admitted.

## Experimental TextButton completion — 2026-10-11

The historical first slice and H1–H3 results below remain preserved. The owner's
2026-10-12 direction supersedes the stopped arbitrary-content proposal with
[accepted native-first H4](adr/0037-button-content-projection-and-native-fitting.md#h4-native-first-title-image-and-styling-completion--accepted-scope).
Implementation and current gate results are in the
[continuation record](tasks/stage_2_text_button_implementation.md#native-first-h4-completion--2026-10-12).
Neither arbitrary Widget content nor full Flutter Material rendering is admitted.

### Approved expansion: verification boundary

The following inventory describes the owner-approved implemented native-compatible
H1–H4 surface; the continuation record distinguishes runtime passes from any
remaining final gate. Historical classifications below are not current omissions.

Flutter API verified: complete local pinned TextButton/default and icon constructors,
ButtonStyle, styleFrom, Icon, IconData, IconTheme/Data and border/value declarations.
Flutter baseline: **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Ten additional pinned H4 oracle cases
pass, alongside the unchanged 23-case H1–H3 evidence.

| Complete pinned entry group | Implemented mapping / remaining classification |
|---|---|
| Default constructor: `key`, `onPressed`, `child`, `onLongPress`, `onHover`, `onFocusChange`, `style`, `focusNode`, `autofocus`, `statesController`, `clipBehavior`, `isSemanticButton` (all 12) | Normal keys, latest nullable callbacks, native events/focus and caller-owned controller lifetime. Plain or native-representable single-line rich Text through retained non-layout wrappers. Clip null resolves none; semantic role null resolves true. Unsupported layout/content fails before publication. |
| `.icon`: ten shared entries excluding child/role, plus `icon`, required `label`, `iconAlignment` (all 13) | Actual registered IconData glyph + native plain/attributed title, or null-icon label. Real native image/tint/size/gap/direction/clear. Eligible non-layout wrappers retained. No `isSemanticButton` argument upstream or here. |
| `enabled`, `tooltip`, deprecated base `iconAlignment` | Enabled OR semantics implemented. Tooltip deferred to tooltip subsystem; ignored deprecated base field not exposed. |
| Flutter implementation members `createState`, `defaultStyleOf`, `themeStyleOf`, `allOrNull`, `defaultColor`, `scaledPadding`; ButtonStyleButton base | Not admitted as Flutter rendering/state facade. Existing Element/native-control and theme owners provide implementation. |
| ButtonStyle admitted (17) | textStyle, foregroundColor, backgroundColor, overlayColor, padding, minimumSize, fixedSize, maximumSize, alignment, iconColor, iconSize, iconAlignment, side, shape (iOS only), visualDensity, tapTargetSize, enableFeedback. Widget → component theme → native default, per-state null fallthrough and explicit child precedence. |
| ButtonStyle deferred (2) | mouseCursor: native pointer-cursor mapping; elevation: future native ElevatedButton profile. |
| ButtonStyle not admitted (6) | shadowColor, surfaceTintColor, animationDuration, splashFactory, backgroundBuilder, foregroundBuilder: no approved Flutter layer/shadow/ink or caller-owned feedback timing. |
| styleFrom admitted (20) | foregroundColor, backgroundColor, disabledForegroundColor, disabledBackgroundColor, overlayColor, textStyle, padding, minimumSize, fixedSize, maximumSize, alignment, iconColor, disabledIconColor, iconSize, iconAlignment, side, shape (iOS only), visualDensity, tapTargetSize, enableFeedback. |
| styleFrom deferred (3) | enabledMouseCursor, disabledMouseCursor, elevation; same named native subsystems above. |
| styleFrom not admitted (6) | shadowColor, surfaceTintColor, animationDuration, splashFactory, backgroundBuilder, foregroundBuilder. |
| ButtonStyle methods | Existing copyWith/merge/equality/hash include admitted fields. lerp and Flutter diagnostics deferred to animation/value/diagnostic subsystem; no platform feedback timing control. |
| Icon constructor | icon, key, size, color, semanticLabel, textDirection, applyTextScaling, fontWeight admitted. fill, weight, grade, opticalSize deferred to native variable-font support; shadows/blendMode not admitted without a native leaf mapping. |
| IconData constructor/properties | codePoint, fontFamily, fontPackage, matchTextDirection admitted, equality/hash implemented. fontFamilyFallback deferred to native font-fallback verification. No silent fallback/substitution. |
| Icons catalogue | All 8,825 pinned constants admitted on Android with original identifiers, code points and mirror flags; the existing `fontPackage: natively_widgets` deviation remains. Generated from the pinned source, with every scalar verified in the shipped font cmap. `Icons.adaptive` and its 20 getters remain deferred. On iOS use explicit `Icon.adaptive` pairing; Material identities are never reinterpreted. |
| IconTheme / IconThemeData | Complete constructor/member inventory deferred to IconTheme foundation using existing inherited tracking. No implicit nonexistent IconTheme. |
| Border/shape and density values | Uniform BorderSide; circular uniform RoundedRectangleBorder and StadiumBorder on iOS only. Explicit Android button shapes are not admitted (owner decision 2026-10-26); native Expressive variants own shape/state motion. VisualDensity standard/comfortable/compact and value arithmetic, MaterialTapTargetSize padded/shrinkWrap. Custom/unequal/elliptical paths and save-layer clip fail explicitly. |

The complete **25** ButtonStyle fields and **29** styleFrom arguments are accounted
for; exact typed mappings and remaining transitive classifications are in ADR-0037
H4. Unsupported/deferred arguments are absent, so explicit use fails at compile
time; unsupported admitted-value shapes/content fail before native publication.

Intentional deviations: native UIKit/Material appearance, fitting, single-line
truncation and linear scale; no arbitrary Widget child layout. Explicit padded
hit targets allocate the actual native control (including its shape/background)
at least 48+4h by 48+4v subject to parent constraints, rather than Flutter's separate
visual/hit boxes. Default targets retain platform defaults. Nine native alignment
anchors only. iOS excludes foreground-derived Material overlays, preserves explicit
overlay provenance and native fade. enableFeedback=false controls Android
sound/haptic flags, not native visual or OS accessibility feedback. Standalone
Icon defaults to explicit values/local media/native tint until IconTheme admission.
No native framework/dependency/SDK upgrade, environment or navigation change.

### Historical first-slice admission

[ADR-0037](adr/0037-button-content-projection-and-native-fitting.md) A–F and the
narrow UIKit preferred-fit amendment are owner-approved. The
[implementation](tasks/stage_2_text_button_implementation.md) passes G1–G7 for the
first direct-concrete-single-line-plain-Text subset only. This supersedes the
historical Widget-child blocker for that subset, not arbitrary content or AppBar.

Flutter API verified: actual pinned `text_button.dart`, `button_style_button.dart`,
`button_style.dart`, `widgets/text.dart` and the earlier complete family inventory
were rechecked before closure. Flutter baseline: **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Source hashes and exact inventories are
in the [audit](tasks/stage_2_text_button_evidence/checks/flutter-api-audit.json).
[Earlier complete family/style audit](tasks/stage_2_button_variants_appbar_dependency_review.md#3-complete-pinned-flutter-button-family-api-audit)
continues to classify the untouched constructors/transitive types. Missing members
are not silently implemented or declared permanently impossible.

| Default constructor entry / corresponding property (all 12 entries) | Pinned contract | Completion classification |
|---|---|---|
| `key` | `Key?`, null; const constructor | admitted now: normal Element/key compatibility. |
| `onPressed` | required `VoidCallback?` | admitted now: native disabled state when null, no event registration, latest callback after compatible update. |
| `child` | required non-null `Widget`; inherited property remains `Widget?` | admitted now with owner-approved direct plain Text restriction; actual mounted projected Element, no separate native label. |
| `onLongPress` | `VoidCallback?`, null | deferred: separate native-button interaction slice using native recogniser/long-click and existing events. |
| `onHover`, `onFocusChange` | `ValueChanged<bool>?`, null | deferred: same native interaction slice, real platform event ingress. |
| `focusNode`, `autofocus` | `FocusNode?` null; bool false | deferred: separate native-button focus integration/eligibility/lifecycle slice. |
| `style` | `ButtonStyle?`, null | not admitted: complete Flutter state-resolved style facade has no approved native mapping. Child's admitted TextStyle is a narrower existing contract. |
| `clipBehavior` | `Clip?`, null | not admitted: native button internals are not Flutter layer builders/clipping. |
| `statesController` | `MaterialStatesController?`, null | not admitted: external state-controller lifetime/resolution is not a native state setter. |
| `isSemanticButton` | inherited `bool?`, defaults true | not admitted as a parameter/property: this subset always has one real native accessible button. |

`TextButton.icon` has **13 entries**: the ten shared entries above excluding
`child` and `isSemanticButton`, plus `Widget? icon` (null), required `Widget label`
and `IconAlignment? iconAlignment` (null). It is non-const and defaults clip to
`Clip.none`. The whole constructor is **deferred** to the native icon/label content
slice; key/callback keep their existing mapping, interaction/focus entries keep
the deferrals above, and style/clip/states remain not admitted. Icon/label requires
actual resource/Element lifecycle and whole-control fitting; absence of an icon
upstream does not admit this constructor early. No `label` string convenience.

Inherited computed `enabled` is admitted as `onPressed != null`. Upstream uses
`onPressed != null || onLongPress != null`; this subset has no long-press callback.
There is no enabled constructor parameter. Inherited `tooltip` and deprecated
base `iconAlignment` are not admitted: the full tooltip contract is unapproved,
and upstream ignores the deprecated field. No `ButtonStyleButton` public base,
`createState`, `defaultStyleOf`, `themeStyleOf`, `allOrNull`, `defaultColor` or
`scaledPadding` facade is admitted; these belong to Flutter state/style/render
implementation rather than this native control's Widget/Element adapter.

`TextButton.styleFrom` is **not admitted as a whole**. Every one of its **29**
nullable optional arguments (default null) remains explicitly classified:

| Exact arguments | Classification / later native intent |
|---|---|
| `foregroundColor`, `backgroundColor`, `disabledForegroundColor`, `disabledBackgroundColor`, `iconColor`, `disabledIconColor` | deferred native appearance/resource intent; no styleFrom API or custom disabled policy is admitted now. |
| `textStyle`, `padding`, `iconSize`, `iconAlignment`, `alignment` | deferred native font/content-geometry intent in later appearance/icon slices; not full Flutter TextStyle/placement equivalence. |
| `side`, `shape` | deferred native stroke/corner intent; arbitrary Flutter paths/borders not admitted. |
| `minimumSize`, `fixedSize`, `maximumSize` | not admitted as style entries: approved intrinsic fit/outer constraints do not establish a ButtonStyle sizing/hit-target facade. |
| `shadowColor`, `surfaceTintColor`, `overlayColor`, `elevation` | not admitted for cross-platform Material shadow/elevation/overlay semantics; Android elevation alone is not that contract. |
| `enabledMouseCursor`, `disabledMouseCursor`, `visualDensity`, `tapTargetSize` | not admitted: no approved cursor/density/Material hit-target facade. |
| `animationDuration`, `enableFeedback`, `splashFactory`, `backgroundBuilder`, `foregroundBuilder` | not admitted: platform feedback/animation and title ownership remain authoritative; no Flutter ink/layer renderer. |

Direct Text admits only its current constructor's data/key/style/alignment/
direction/semantics, with current TextStyle colour/size/weight/style/family.
The [complete Text/TextStyle inventory](#phase-12-api-fidelity-closure-text-textrich-selectabletext-and-selectabletextrich)
retains its existing classifications; no new Text parameter or implicit
DefaultTextStyle is introduced. Text.rich, line separators, Text subclasses,
wrappers, icons and arbitrary subtree flattening are explicitly rejected.
Projected Text retains logical lifecycle, key and inherited dependencies but no
physical label ID/frame; the button's native title owns layout and accessibility.

Intentional deviations: native default system UIKit / locally themed installed Material
TextButton appearance, insets/minima and preferred metrics rather than identical
Flutter Material pixels; native single-line truncation/centred default; current
14/system typography and local linear scale rather than Material defaults/nonlinear
TextScaler; explicit foreground applies only to enabled content and clearing
restores native defaults. UIKit raw preferred fit may exceed outer bounds; Dart
constrains the final frame, independently verified at restrictive allocations.
Native contrast is honoured; synthetic contrast does not create a palette.

Two public Dart cases include 11 compilation fixtures; the pinned oracle's one
test independently verifies const/key, inherited Widget? child, disabled/null and
current callback/retained Element semantics. It does not compare native geometry
or Material painting. One shared actual-runtime flow per platform independently
verifies geometry, native input, title/font/colour/scale/appearance, coverage,
return/removal/cleanup and one accessible retained button. See the
[evidence](tasks/stage_2_text_button_evidence/README.md) for separate counts/layers.
Generic Button remains experimental and unchanged in public semantics. Rich text,
icon variants, wrappers, arbitrary child hosting and the remaining button family
are deferred/unadmitted as above; AppBar and Proposed/BLOCKED ADR-0036 remain separate.

## Stage 3 IconButton and native AppBar implementation audit

**Implementation authorised; public/runtime admission pending verification.**
The owner-approved
[Android native-item reorder exception](adr/0037-button-content-projection-and-native-fitting.md#android-keyed-item-reordering--accepted-exception-2026-10-13)
resolves the earlier identity stop; affected-only native replacement still requires
focused acceptance.
The classifications below are targets, not completed API admission.
The [current implementation checkpoint](tasks/stage_2_native_app_bar_api_preimplementation.md#stage-3-implementation-and-runtime-checkpoint--2026-10-13)
separates deterministic/native-host evidence from public input and visible
feedback gates. Android's accepted affected-only reorder exception does not
waive either runtime gate or UIKit's retained-item requirement.
The owner's 2026-10-13 approval and [ADR-0037 I](adr/0037-button-content-projection-and-native-fitting.md)
supersede the earlier custom-view AppBar proposal. This inventory records the
implementation target, not a passing native acceptance result.

Flutter API verified: `material/icon_button.dart`, `icon_button_theme.dart` and
`app_bar.dart` from Flutter **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The four IconButton constructors each
have the following complete 26-entry inventory (shared nullable defaults unless
specified). The native profile is selected by the constructor; it is not a
TextButton fitting profile.

| Entries | Implementation classification and mapping |
|---|---|
| `key`, required nullable `onPressed`, required `icon`, `selectedIcon`, `isSelected` | Admitted target: ordinary keyed lifecycle, current native callbacks, mounted glyph projection, native selected/disabled state. Null `onPressed` disables even with a non-null long-press callback. Null selection is nonselectable. |
| `iconSize`, `padding`, `alignment`, `constraints`, `visualDensity` | Admitted target: native image/content insets and alignment, Dart outer constraints/density, separate native whole-control fitting. Native minima may differ from Material's visual/hit-box split. |
| `color`, `disabledColor`, `focusColor`, `hoverColor`, `highlightColor`, `style` | Admitted target only for existing state-resolved native ButtonStyle entries; explicit interaction colours are native effects, not Flutter ink. UIKit excludes implicitly derived Material overlays. |
| `onHover`, `onLongPress`, `focusNode`, `autofocus` (false), `statesController` | Admitted target for standalone controls: existing native events/focus owner; no Dart replay of native transient state. Hosted items explicitly reject these configurations. |
| `tooltip`, `enableFeedback` | Admitted target: native help/accessibility text and Android sound/haptic flags; no cross-platform Material tooltip painter or suppression of system accessibility/visual feedback. |
| `splashRadius`, `splashColor`, `mouseCursor` | Not admitted: Flutter ink radius/paint and Flutter mouse cursor have no approved native mapping. Omitted constructor arguments fail at Dart compilation. |

`IconButton.styleFrom` has exactly 26 nullable entries. Admitted target:
`foregroundColor`, `backgroundColor`, `disabledForegroundColor`,
`disabledBackgroundColor`, `focusColor`, `hoverColor`, `highlightColor`,
`overlayColor`, `minimumSize`, `fixedSize`, `maximumSize`, `iconSize`, `side`,
`shape`, `padding`, `visualDensity`, `tapTargetSize`, `enableFeedback`, `alignment`.
These resolve through the existing ButtonStyle/native mapping. Not admitted:
`shadowColor`, `surfaceTintColor`, `elevation`, `enabledMouseCursor`,
`disabledMouseCursor`, `animationDuration`, `splashFactory`; native profile
feedback and appearance do not admit Flutter shadow/ink execution.

IconButtonThemeData `style`, equality/hash and IconButtonTheme `key`, `data`,
`child`, `of`, notification/wrap are admitted targets through existing inherited
theme dependency ownership. `lerp` and diagnostics are deferred to theme
interpolation/diagnostic support; no animation owner is added. No IconTheme or
arbitrary Widget icon composition is admitted by this task.

AppBar's complete **34-entry** pinned constructor inventory remains recorded in
[the existing audit](tasks/stage_2_native_app_bar_api_preimplementation.md#2-pinned-flutter-contract-and-complete-inventory).
This slice admits only `key`, nullable `title`, nullable `actions`, and nullable
`toolbarHeight`: standard Android mode uses native Expressive intrinsic fitting unless an explicit height is supplied. This deliberately differs from Flutter's default 56. ADR-0042 medium/large reject explicit toolbarHeight. The admitted Scaffold envelope uses native collapse and a native-measured pinned-row reservation; all static Android defaults use content-only native intrinsic measurement, constrained by Dart (capability 2 / NATM-NATR v12). The 112/120 dp resource minima are not complete intrinsic heights. Public leadingWidth remains rejected.
On iOS a non-null height is explicitly rejected: the eligible route's existing
UINavigationController owns the bar and its measured aggregate safe area. AppBar
configures that route's navigationItem without a UIView or allocated bar frame.
A mounted limited Text title supplies native title presentation; an unstyled iOS
title preserves UIKit typography, and explicit font/colour attributes do not
replace UIKit's standard or scroll-edge appearance. Multiple mounted keyed default IconButtons
become system items, with image, tint, selected/enabled state, accessible text and
press callbacks. Unsupported hosted style/interaction or title/action composition
fails before native materialisation. The other 30 constructor entries retain the
explicit defer/not-admitted classifications in the complete audit.

Intentional deviations: native profile fitting, appearance, hit testing and
feedback; system-managed item grouping and item geometry; platform toolbar height;
native help presentation; restricted mounted title/glyph projection. The approved
[primary-scroll correction](#primary-scroll-correction--2026-10-13) supersedes the
earlier allocated iOS body policy: managed primary scroll bodies are full bleed
with UIKit automatic adjustment regardless of `extendBodyBehindAppBar`.
An ordinary default non-scrolling body consumes the residual native top inset
through its measured slot. An explicitly extended body retains that padding in
media. Scaffold's false default is unchanged. Controller-managed iOS visual/navigation acceptance
remains pending; matching scroll geometry does not establish working back swipes.
iOS uses
real available Liquid Glass with older native fallbacks. Android uses installed
MDC 1.13.0 and AppCompat Toolbar. The historical system-item-only restriction is superseded by the approved shared
hosting amendment below. No Flutter Material renderer or new navigation owner is
introduced.

### Review-finding re-audit — 2026-10-21

**Re-audit after the three 2026-10-21 review corrections; no admission or
classification is widened.** The corrections are recorded in the
[task record](tasks/stage_2_native_app_bar_api_preimplementation.md#review-finding-corrections--2026-10-21).
Public/runtime admission remains pending the open native gates listed there.

Flutter API verified: constructor and public-member inventories re-extracted
from `git show d3b14c876900e553bc736ca19295fc09e3853e8e:<file>` for
`material/icon_button.dart`, `icon_button_theme.dart`, `app_bar.dart` and
`scaffold.dart`. Counts confirmed: IconButton, `.filled`, `.filledTonal` and
`.outlined` 26 each; `IconButton.styleFrom` 26; IconButtonThemeData 1;
IconButtonTheme 3; AppBar 34; Scaffold 28.
Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Classification key: **A** admitted now (implemented with the stated native
mapping, experimental); **D** deferred to the named scope, which has a concrete
native path; **N** not admitted, with the native-capability reason. An entry
that is absent from the Natively constructor fails at Dart compilation; that is
the enforcement mechanism, not the classification reason.

#### IconButton — all four constructors (identical 26-entry inventory)

The constructor selects a Material profile on Android. On iOS, standard,
filledTonal and outlined use native glass (plain before iOS 26); filled uses
prominent glass (filled before iOS 26). No implicit outline is drawn.
An explicit side remains an override. Explicit shape is admitted on iOS only; Android rejects local/theme/styleFrom shape properties before transport so the native Expressive shape and state animations survive. Omitted icon sizes use
native control sizing on iOS (measurement v7); explicit sizes remain honored.
The complete 26-entry constructor and styleFrom inventories below remain
unchanged by this default-mapping correction.

| Entry | Class | Mapping or reason |
|---|---|---|
| `key` | A | Ordinary keyed Element/native identity. |
| `onPressed` (required, nullable) | A | Current native activation callback. Null disables, even with `onLongPress`. |
| `icon` (required) | A | Mounted glyph projected into the native image. |
| `selectedIcon`, `isSelected` | A | Native selected state and glyph; null selection is non-selectable. |
| `iconSize`, `padding`, `alignment` | A | Native image size, content insets and alignment through ButtonStyle; configured hosting uses the same native configuration. |
| `constraints`, `visualDensity` | A | Dart outer constraints/density as min/max size; native whole-control fitting is separate. Hosted controls fit these bounds inside the native toolbar slot. |
| `color`, `disabledColor` | A | Native foreground tint per state. `color` is also admitted for hosted items (bar item tint). |
| `focusColor`, `hoverColor`, `highlightColor` | A | State-resolved native overlay effect. **Corrected 2026-10-21:** without a fallback, unlisted states resolve to the native default instead of throwing. Also admitted on visible configured hosted controls; overflow represents only the primary action. |
| `style` | A | Existing ButtonStyle/native mapping, merged over the constructor values. Also admitted on visible configured hosted controls; overflow represents only the primary action. |
| `onHover`, `onLongPress`, `focusNode`, `autofocus` (false), `statesController` | A | Existing native event/focus owner; no Dart replay of native transient state. Also admitted on visible configured hosted controls; overflow represents only the primary action. |
| `tooltip` | A | Native accessibility/help text; the hosted bar item's accessibility label. |
| `enableFeedback` | A | Android sound/haptic flags. iOS keeps system feedback. Also admitted on visible configured hosted controls; overflow represents only the primary action. |
| `splashRadius`, `splashColor` | N | Flutter ink-splash paint; native controls draw their own press feedback, and replacing it would require Natively-owned rendering. |
| `mouseCursor` | N | No approved mapping to UIKit pointer interactions or Android PointerIcon for this control. |

Hosted default representable IconButtons keep the system-item mapping. Other
admitted constructor/style/event configurations now select shared configured
native control hosting in either slot (25 October amendment below).

#### `IconButton.styleFrom` (26 entries)

| Entries | Class | Mapping or reason |
|---|---|---|
| `foregroundColor`, `backgroundColor`, `disabledForegroundColor`, `disabledBackgroundColor`, `overlayColor`, `minimumSize`, `fixedSize`, `maximumSize`, `iconSize`, `side`, `shape`, `padding`, `visualDensity`, `tapTargetSize`, `enableFeedback`, `alignment` | A | Existing TextButton/ButtonStyle native mapping; `shape` is iOS-only, with explicit Android shape input not admitted. |
| `focusColor`, `hoverColor`, `highlightColor` | A | State overlay on the base `overlayColor`; same null-fallback correction as the constructor. |
| `shadowColor`, `surfaceTintColor`, `elevation` | N | Material shadow and surface-tint rendering; native button profiles own their appearance, and no native elevation mapping is approved. |
| `enabledMouseCursor`, `disabledMouseCursor` | N | Same reason as `mouseCursor`. |
| `animationDuration` | N | Native controls own their state-transition animation. Admitting it would need a Dart-driven animation path (ADR-0007). |
| `splashFactory` | N | Flutter ink factory; no native equivalent. |

#### IconButtonThemeData and IconButtonTheme

| Entry | Class | Mapping or reason |
|---|---|---|
| `IconButtonThemeData({style})`, `style` | A | Inherited ButtonStyle, resolved under the local style. |
| `==`, `hashCode` | A | Value equality on `style`. |
| `IconButtonThemeData.lerp` | D | Theme interpolation scope; no animation owner is added. |
| `IconButtonThemeData.debugFillProperties` | D | Diagnostics scope; Natively has no DiagnosticPropertiesBuilder surface yet. |
| `IconButtonTheme({key, data, child})`, `data` | A | InheritedWidget dependency ownership. |
| `IconButtonTheme.of` | A | ADR-0054 adds ThemeData.iconButtonTheme. Nearest component theme wins; without one, the application ThemeData fallback supplies its style. The prior application-theme gap is closed and covered by inherited replacement tests. |
| `wrap`, `updateShouldNotify` | A | Same behaviour. Natively has no `InheritedTheme` supertype, so `wrap` is a member rather than an override. This follows the approved [15A deferral](tasks/phase_15a_theme_foundation_preimplementation.md) of the `InheritedTheme` capture API to overlay/detached-content integration; it is not a new deviation. `InheritedTheme.capture`/`captureAll` and `is InheritedTheme` checks fail at compile time; nothing behaves differently at runtime. |

#### AppBar (34 entries)

The 2026-10-11 proposal table in [§2](tasks/stage_2_native_app_bar_api_preimplementation.md#2-pinned-flutter-contract-and-complete-inventory)
is preserved as history. See the [Phase 15 AppBar readiness audit](tasks/appbar_phase15_readiness.md)
for the current native runtime boundaries and component theme inventory.

| Entry | Class | Mapping or reason |
|---|---|---|
| `key` | A | Keyed Element identity; the native bar is owned by the route (iOS navigationItem) or the Toolbar (Android). |
| `title` | A | Plain `Text` with native typography, color and direction. ADR-0045 also admits supported passive composition in the compact title slot. Plain rich text, explicit Text alignment and multiline native titles remain outside the native label mapping. |
| `actions` | A | Ordered admitted Buttons, TextButtons and IconButtons, through system-item or configured-control hosting. Keyed item identity is retained; native visibility/overflow is platform-owned. |
| `toolbarHeight` | A | Android standard: explicit height or native Expressive intrinsic height, constrained by Dart; native sizing intentionally differs from Flutter's default; ADR-0042 medium/large reject explicit height. iOS: a non-null value throws, because UINavigationController owns the bar height. |
| `leading` | A | One admitted button, including component wrappers, in a separate retained slot. Explicit leading replaces implied back/up and runs only its own callback. Arbitrary widgets remain unadmitted. ADR-0041 and the shared hosting amendment. |
| `automaticallyImplyLeading` | A | Defaults true; native page-back inference in the nearest stack. False hides the native back item. Drawer and fullscreen-dialog CloseButton implication remain deferred to their scaffold/route scopes. UIKit custom/hidden back disables the tested edge/content swipes; no compensation. |
| `leadingWidth` | N | Non-null throws; UIKit and Toolbar own leading geometry. |
| `automaticallyImplyActions` | N | It infers an end-drawer button; `Scaffold.endDrawer` is not admitted (no native drawer mapping). |
| `flexibleSpace` | D | Collapsing/large-header scope: large titles on UIKit, CollapsingToolbarLayout on Android. Arbitrary composition inside a native bar background is N unless that scope approves a host. |
| `bottom` | D | Tabs scope: TabLayout in AppBarLayout on Android. An iOS mapping must be verified in that scope before admission. |
| `backgroundColor`, `foregroundColor`, `shadowColor` | A, experimental | ADR-0063 maps optional paint onto existing UIKit and Android owners. UIKit keeps its expanded modern scroll-edge material. Android outline shadow paint follows native availability and elevation. Both use semantic/native defaults on clear. |
| `titleTextStyle` | A, experimental | Explicit family, size, weight, italic and color on the plain native title. The corresponding subtitle style is a Natively extension. Composed content styles its descendants. |
| `iconTheme`, `actionsIconTheme`, `toolbarTextStyle` | A | Scoped size/tint of projected native glyphs and native font/color defaults for hosted labels. Explicit item styles win. Arbitrary subtree inheritance and variable-icon effects are outside this scope. |
| `elevation` | A, experimental | Finite nonnegative dp on a supported standard static Android bar. An explicit zero overrides theme elevation; omission restores the current native default. UIKit, legacy hosts, expanded, Search and custom leading hosts keep native elevation. |
| `scrolledUnderElevation` | A, experimental | Finite nonnegative lift target in the Android medium/large envelope with an admitted primary vertical scroll view. Material decides when to lift and owns the resting state. Clear restores the stock target policy. UIKit, standard bars, Search and earlier hosts keep native defaults. |
| `notificationPredicate` | N | Arbitrary Dart scroll notification filtering has no admitted native mapping. The registered primary scroll supplies the UIKit scroll-edge or Material lift target. |
| `centerTitle` | A, experimental | Nullable compact native placement preference, default null. Android compact override wins; otherwise true→native center, false→logical start, null→native defaults. Expanded placement is independent. Compact subtitles follow; composed titles move only at their native root. On iOS 16+, false selects the public browser title region; true/null restore navigator placement, preserving native fitting, Back and transitions. Explicit false requires AppBar-content capability 3; older hosts retain true/null behavior. The 7 November owner-approved ADR-0042 amendment supersedes the initial iOS no-op. The nearest AppBarTheme can supply compact placement. Native geometry remains authoritative. See the [complete repeated 34-entry audit](tasks/app_bar_center_title_2026-11-03/api-audit.md) and approved ADR-0042 amendment. |
| `titleSpacing`, `actionsPadding` | A | Standard Android native title margins and trailing menu spacing. Android native fitting, content insets and overflow retain their semantics. Expanded bars and UIKit retain native placement. |
| `systemOverlayStyle` | N | The full Flutter system overlay style has no admitted mapping. `statusBarIconBrightness` is a Natively extension for native status icons on an ordinary full-window Android page. System backgrounds, lower-bar icons and contrast enforcement remain window-owned. |
| `surfaceTintColor` | N | Material surface tint; no native bar equivalent. |
| `shape` | N | Arbitrary ShapeBorder clipping of a native bar requires custom rendering. |
| `primary` | N | Scaffold and UINavigationController already own the top safe area; an inner switch would add a second inset owner. |
| `excludeHeaderSemantics`, `useDefaultSemanticsOrder` | N | Native bars expose platform header semantics and ordering; overriding them would replace platform accessibility ownership. |
| `toolbarOpacity`, `bottomOpacity` | N | Flutter toolbar fading has no native mapping that doesn't fight the platform's bar transitions. |
| `forceMaterialTransparency` | N | Material-specific transparency contract; native bars use their own appearance. |
| `clipBehavior` | N | Material-internal clipping toggle; native containment is platform-owned. |
| `animateColor` | N | Material colour animation; native bars own their transitions. |

AppBar members: `preferredSize` and static `preferredHeightFor`, together with
PreferredSizeWidget/PreferredSize, are **D** to the preferred-size compatibility
gate. Scaffold's measured `Widget?` slot does not need them. StatefulWidget
`createState` compatibility is **N**: AppBar is configuration for a native-owned
bar.

#### Scaffold (28 entries) — classifications unchanged

The 2026-10-21 correction changed only which layer owns the iOS top inset for a
controller-managed AppBar, including one extracted behind a wrapper widget. No
constructor entry or member changed. The admitted nine (`key`, `body`, `appBar`,
`bottomNavigationBar`, `floatingActionButton`, `backgroundColor`,
`resizeToAvoidBottomInset`, `extendBodyBehindAppBar`, `extendBody`) and the 19
deferred/not-admitted entries keep the classifications and reasons in the
[15E 28-entry audit](tasks/phase_15e_bottom_body_extension_preimplementation.md#3-pinned-flutter-api-audit-and-semantic-precedent):

- **D:** `floatingActionButtonLocation`, `persistentFooterButtons`, `persistentFooterAlignment`, `persistentFooterDecoration`.
- **N:** `floatingActionButtonAnimator`.
- **N:** the ten drawer entries.
- **N:** `bottomSheet`, `bottomSheetScrimBuilder`.
- **N:** `primary`, `restorationId`.

The re-extracted inventory matches that list entry for entry.

TextButton is not re-audited: only its private `_TextButtonOverlay` null
fallback changed, and that is reachable from TextButton only through
`IconButton.styleFrom`.

Intentional deviations: unchanged from the
[Stage 3 audit](#stage-3-iconbutton-and-native-appbar-implementation-audit). Of the
two IconButtonTheme items above, `wrap` follows an approved 15A deferral; the `of`
fallback is pending an owner decision. Additionally, an AppBar placed behind a
wrapper widget is treated exactly like a direct one. Flutter's Scaffold has no
equivalent distinction, because it never delegates the bar to a native
controller.

## ADR-0038 adaptive icon audit — 2026-10-21

Flutter API verified: pinned `Icon` (14 fields, no `Icon.adaptive`),
`IconData`, `Icons` (8,825 constants), `Icons.adaptive` /
`PlatformAdaptiveIcons` (20 getters) and `CupertinoIcons` (1,322 font
constants).
Flutter baseline: **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Status: **experimental**. Fixed-pair direction is verified on iOS 26.4 and 27.0;
other releases retain visual acceptance gaps (see
[ADR-0038](adr/0038-adaptive-native-icons.md#open-acceptance-gate-directional-symbols-on-other-ios-versions)).

| Entry | Classification |
|---|---|
| `Icon` (default constructor) | Unchanged admitted set (`icon`, `key`, `size`, `color`, `semanticLabel`, `textDirection`, `applyTextScaling`, `fontWeight`). Deferred and not-admitted entries as in the table above. |
| `Icon.adaptive` | **Natively extension**, not a Flutter API. Admitted now: `key`, `material` (required; becomes `icon`), `sfSymbol` (required), `size`, `color`, `semanticLabel`, `textDirection`, `applyTextScaling`, `fontWeight`. `fill`, `weight`, `grade`, `opticalSize`, `shadows` and `blendMode` are not parameters, so none is silently ignored. |
| `Icon.sfSymbol` | Natively extension property; null for a plain `Icon`. |
| `SFSymbol`, `SFSymbols` | Natively extensions naming Apple system symbols. Catalogue-only (private constructor). All 9,524 names in Apple SF Symbols 27.0 (140)'s public release inventory, with own `introducedIn`; includes public aliases, localized/directional forms and usage-conditioned identities. Unavailable selections fail explicitly. The 53 legacy-only candidates lacking release/public-API evidence are individually recorded, not classified as private merely by omission. See the [catalogue contract](../tool/icon_catalogues/README.md). |
| `fontWeight` | Admitted on both resources: a declared static font face on Android, `UIImage.SymbolWeight` on iOS (100 ultraLight … 900 black; null means 400). Bundled MaterialIcons contains only weight 400; other weights fail explicitly in Dart, without synthetic bolding or fallback. |
| `textDirection` / `Directionality` | Material keeps `matchTextDirection` mirroring. The existing `arrowBackward` pair keeps per-icon Dart selection of fixed LTR/RTL resources. All other SF names remain unchanged; UIKit owns native adaptation. Dart direction cannot uniformly force a variant across native button/bar images and label attachments. No symbol mirroring, bar trait override or sibling reordering is added. This is the owner-approved 2026-11-04 compatibility amendment. |
| `CupertinoIcons` | **Not admitted.** It is an icon font, not Apple's system symbols. |
| `Icons.adaptive` / `PlatformAdaptiveIcons` | **Deferred**: unchanged Flutter selection among Material variants, outside this subphase. |
| `IconButton.icon`, `selectedIcon`, `AppBar.actions` | Unchanged composition. They take any `Icon`, including `Icon.adaptive`, and share one resolution and measurement contract. No `sfSymbol` parameters on consumers. |

Intentional deviations:

- **Font-backed icons on iOS (SF Symbols only).** On iOS every non-null
  `IconData` fails with an actionable `UnsupportedError` naming `Icon.adaptive`.
  That includes `Icons.*`, application fonts and package fonts, in a standalone
  `Icon`, `IconButton` and AppBar actions. Flutter would draw the glyph. This
  supersedes the earlier custom-font exception. `Icon(null)` stays an empty
  square, and Android renders font icons as before.
- **`Icon.adaptive` needs a native platform.** It fails explicitly
  (`StateError`) with no measurement context.
- **Native SF Symbol sizing (owner-approved).** An adaptive icon's size is the
  native symbol configuration's point size. It does not guarantee square image
  bounds or identical button dimensions across platforms; symbols keep their
  natural proportions.
- **Standalone native symbol bounds (owner-approved).** The iOS leaf uses
  the configured image's natural intrinsic bounds, measured through v6 record
  kind 2. Dart applies parent constraints; maxima smaller than natural bounds
  fail with an actionable layout error rather than clipping or rescaling. This intentionally differs from
  Flutter's square icon box. Empty icons and Android retain square layout.
  See ADR-0038, *Sizing*.
- **iOS hosts below measurement v6** reject SF Symbol requests instead of
  falling back.


### Icon catalogue completion audit — 2026-10-21

Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The importer inventories every
`static const IconData` declaration and fails unless all 8,825 parse; all are
admitted with unchanged names/scalars/directional flags. It preserves the
previously recorded package-font namespace deviation. `Icons.adaptive` and
`PlatformAdaptiveIcons`' complete 20-getter surface remain deferred to a separate
Material adaptive-selection decision; explicit SF pairing does not implement it.
The complete `Icon` and `IconData` parameter/property classifications above are
unchanged; catalogue expansion adds no constructor parameter to either.

`SFSymbol.introducedIn` and the generated `SFSymbols` names are intentional
Natively extensions. The constructor remains private; identity, name, fixed
variants, `directional`, `resolve`, equality and hash semantics are unchanged.
The 2026-11-04 catalogue amendment admits all 9,524 public release names and
accounts for 53 additional legacy-only candidates in the generated report.
Every admitted name has its own recorded introduction version; all previous
6,171 identifiers/versions are preserved. Numeric/keyword prefixing and injective
collision suffixing are documented in the catalogue README. These names are not claimed to
match Flutter's `CupertinoIcons`. SF-only iOS rendering, explicit independent
pairing, and native symbol sizing remain intentional deviations.

Re-audit, 2026-11-04: this expands an existing Natively-only catalogue and changes
the direction promise by explicit owner approval. No Flutter-like constructor
parameter/property is added or removed. The complete 14-entry `Icon` and existing
`IconData` classifications above remain: admitted now, deferred and not-admitted
sets are unchanged. `SFSymbol.directional` still reports a curated Dart pair;
false permits native adaptation. UIKit owns rendering and container-dependent
direction; `introducedIn` is metadata, not a runtime capability query. Missing
native resources retain explicit measurement/mutation rejection with a native
diagnostic, never an implicit replacement. Apple usage conditions remain required.
See the [implementation and evidence](tasks/sf_symbols_catalogue_2026-11-04/README.md).

### IconButton: independent iOS control size (22 October 2026)

Flutter API verified: IconButton's four constructors against the pinned Flutter
3.47.2 `packages/flutter/lib/src/material/icon_button.dart` (26 parameters each).
The existing complete parameter classifications remain unchanged; this amendment
adds no admission or removal of a Flutter parameter. `Icon.size`, `iconSize`,
constraints and padding retain their recorded contracts.

Intentional deviation / Natively extension: all four constructors additionally
accept `ios: IOSIconButtonStyle(controlSize: ...)` (mini, small, medium, large).
The top-level `iosControlSize` was removed by owner approval on 23 October 2026.
It selects UIKit buttonSize independently of the symbol's explicit point size.
Omission preserves native default sizing. The explicitly platform-scoped option
is inapplicable on Android and produces no Android configuration or measurement
change. Hosted controls admit it through constrained native fitting; system-item
styling remains separate. This is not a Flutter API or a claim of Flutter rendering equivalence.

### IconButton: opt-in platform style separation (22 October 2026)

Flutter API verified: all four pinned Flutter 3.47.2 IconButton constructors and
relevant public properties, rechecked against material/icon_button.dart; existing
full inventory classifications above remain unchanged. New intentional extension:
`ios: IOSIconButtonStyle(controlSize:, symbolSize:)`. IOSIconButtonStyle is an
immutable platform configuration, not a Flutter API. Both fields are admitted for
standalone controls through existing native sizing/resource contracts.

With ios present, iOS excludes ButtonStyle and IconButtonTheme.style; Android
retains them unchanged. Without it, previous shared behavior remains. Under the
owner-approved 23 October precedence amendment, explicit ios.symbolSize,
symbolWeight and foregroundColor override shared Icon.size, fontWeight and color.
Null retains the shared Icon value, then the native default. Empty ios
selects native defaults while retaining explicit shared Icon values. Top-level visual
options conflict and fail explicitly. IOSIconButtonStyle selects configured
hosting in AppBar slots; it cannot combine with system-only IOSBarItemStyle. This initial size-only slice is extended by the audited native
appearance amendment below. It makes no new Flutter rendering compatibility claim.


### IconButton: audited UIKit styling extension (22 October 2026)

Re-audit: all four pinned Flutter 3.47.2 constructors (26 entries each),
styleFrom (26 entries), and public properties retain the complete classifications
above. No Flutter parameter is reclassified or added from memory. This is a
Natively-only experimental extension; Android behavior remains unchanged.

Admitted IOSIconButtonStyle fields: controlSize, symbolSize, symbolWeight,
appearance, foregroundColor, backgroundColor, foregroundStateColors,
backgroundStateColors, contentInsets, cornerStyle, cornerRadius, borderColor,
borderWidth. The full UIKit member classification and native ownership reasons
are in [the styling audit](tasks/ios_icon_button_style_audit.md).

Appearance is a UIKit factory, not a Material variant emulation. Explicit iOS
fields override corresponding shared Icon values. Explicit iOS state colors are
not suppressed by Icon.color and are resolved synchronously by UIKit;
its base-color transformations, fitting and feedback remain authoritative. New
fields require measurement v9/mapping 7. Old size-only style remains compatible
with its previously admitted host versions. Explicit glass requires iOS 26+.
Content insets are finite/nonnegative; borderColor requires borderWidth;
cornerRadius requires fixed/dynamic cornerStyle. These restrictions fail loudly.

Deferred: loading/menu content, semantic button roles, custom pointer styling,
background images/outsets/shadows, symbol palette/variable/transition features,
and expanded content alignment. Not admitted: arbitrary native background views,
imperative native-object callbacks, legacy button effects and custom drawing to
imitate another platform. See the audit for every individual member's disposition.

ADR-0038 review correction (22 October 2026): weight-only IOSIconButtonStyle uses
the existing symbol-weight field without enabling v9 appearance/background
semantics. Font-icon rejection identifies the code point rather than retaining a
Material-name catalogue solely for errors. Public constructor/property inventory
and pinned Flutter 3.47.2 classifications remain unchanged.

### Platform-style precedence clarification (23 October 2026)

Flutter API verified: Icon.size/color, IconButton.style and Material 3's inherited
icon styling against pinned Flutter 3.47.2 widgets/icon.dart,
material/icon_button.dart and material/button_style_button.dart. Android retains
explicit child Icon.size/color before button-style values; an unset child field
inherits the resolved style. Button style overriding a button's own top-level
options does not mean it overrides explicit child fields.

Intentional deviation: IOSIconButtonStyle is a Natively platform override;
explicit iOS symbolSize/weight/foregroundColor win over shared child values.
When ios is supplied, Material style/theme do not participate on iOS.
Existing full-surface classifications and experimental status are unchanged.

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

### AppBar iOS grouping extensions — 23 October 2026

The [27 November toolbar color amendment](tasks/app_bar_icon_colors_2026-11-27.md)
updates the historical hosted IconButton rules below. Pinned Flutter 3.47.2
parameters retain their classifications and Android mappings. Natively's
`IOSBarItemStyle` adds only the optional `foregroundColor` extension.
UIKit chooses the native bar item shape and grouping. An isolated prominent
system item can use an authored symbol foreground independently of its fill.
The accepted context for `IOSButtonStyle` now excludes AppBar IconButton
slots. Configured text and ordinary body button styling retain their contracts.
The [29 November correction](adr/0038-adaptive-native-icons.md#owner-correction--native-ios-appbar-iconbutton-identity-2026-11-29)
changes contextual admission on iOS in both AppBar slots. All IconButton
constructors project an image-only system item. Glyph size, tint, enabled
and selected state, ordinary activation, and declared state colors remain
admitted. Shared control geometry, overlay, shape and border have no
UIKit bar-item effect. Control-only focus and hover/long-press callbacks
remain outside this placement's admitted surface. On AppBar button capability
3, MenuAnchor programs a UIKit popover from the system item and can supply the
image from passive composed artwork. The same pinned inventories and
Android/body mappings still apply.

The existing complete pinned Flutter 3.47.2 AppBar inventory (34 constructor
entries) and IconButton inventories (26 entries per constructor, 26 styleFrom
entries) remain the baseline audit. No baseline classification changes.
`AppBar.ios`, `IconButton.ios: IOSIconButtonConfiguration`,
`IOSAppBarStyle.actionGroups`, `IOSBarActionGroup.keys`, and the sealed cases
`IOSIconButtonStyle` / `IOSBarItemStyle` are intentional Natively extensions.
All four IconButton constructors expose the same field. Body buttons reject
IOSBarItemStyle. The AppBar uses IOSBarItemStyle for system-item appearance.
Its owner-approved prominent(fill:) case also maps text-bearing buttons
in either slot to content-only configured controls inside prominent bar items;
UIKit owns their background and toolbar interaction.

IOSBarItemStyle.shared() retains native grouping; standalone() isolates a plain
item; prominent({Color? fill}) requests native prominence with explicit fill.
Standalone and prominent require singleton declared groups. Groups partition keys
in order. Clearing restores plain styling on the retained item. Icon.color and
IconButton.color remain glyph tint; system prominent icon-item contrast is
system-chosen, and only fill selects that representation's background. Text and
image-and-text prominent controls retain configured-button foreground precedence,
including separate symbol/text colors. Fill selects the prominent bar item's
background; null fill uses the native default. Explicit IOSButtonStyle appearances
retain their requested native button factory. Clearing semantic prominence restores
the ordinary toolbar presentation without replacing the item or control.
Shared() alone requires no iOS 26 feature; explicit groups and isolated cases do.
These iOS-only options emit no Android configuration, preserving its current
MenuItem behavior. Partition and singleton validation applies on every platform.
All configuration types have value equality and hashing, with ordered groups and
null distinct from an empty group list. Native features require iOS 26+; Dart
rejects older versions before transport with the setting, requirement and device
version from the host context. Explicit IOSIconButtonStyle glass appearances
use this same availability policy; absent appearances keep existing defaults.
Absent numeric OS version fields (pre-v10 hosts) fail with a host-update diagnostic; resource identities are not parsed.
See ADR-0038's approved
keyed AppBar amendment. The 25 October shared-hosting amendment admits ButtonStyle
through native controls, without changing AppBar title/height/appearance semantics.


### iOS sheet AppBar containment amendment — 23 October 2026

The existing AppBar/Scaffold inventory against Flutter 3.47.2 remains unchanged:
no constructor or property was added by this change. Under the owner-approved
ADR-0037 amendment, the admitted title/actions now also attach to a sheet-owned
UINavigationItem. UIKit supplies sheet chrome and aggregate safe areas; the
existing zero-Dart-slot and explicit SafeArea/primary-scroll rules apply.
This is native presentation behavior, not a claim of Flutter-painted geometry.
Full-screen modal AppBar ownership remains not admitted. Android is unchanged.

## PopScope — deferred navigation admission

PopScope and WillPopScope are not currently implemented. Under ADR-0041's owner
approval (2026-10-23), admitting PopScope or an equivalent onPopInvoked/canPop
veto requires Android implied AppBar up, system back and predictive back to enter
the same veto path. Up must never bypass a veto. Until that admission, implied up
uses the existing guarded canPop/pop path. Admission tests must cover all three
sources; this forward constraint does not claim current pop-veto compatibility.


### ADR-0042 stage-1 large-title extension

Complete AppBar 34-entry and Scaffold 28-entry classifications remain as above;
no SliverAppBar/flexibleSpace widget surface is admitted. Verified pinned baseline:
Flutter 3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e. AppBarTitleSize,
IOSLargeTitleDisplayMode.always and AndroidAppBarStyle/AndroidCollapsingSize are
intentional experimental Natively extensions, not Flutter constructors.

UIKit standard preserves existing behavior. Medium/large share UIKit's large-title
appearance and native scroll collapse. Historical Android stage 1 used static
MDC 1.13 medium/large 112/152 dp slots. Stage 2 now admits native collapse in the
Scaffold envelope; static Expressive sizing uses the accepted ADR-0012
cache-first intrinsic extension (independent capability 2 / NATM-NATR v12).
Standard default height and the collapsed-row reservation also come from native
measurement; explicit standard toolbarHeight remains admitted. Unspecified title
typography fields retain MDC defaults instead of inheriting ordinary Text defaults.
This changes no public height or leadingWidth admission. Explicit toolbarHeight conflicts
with expanded modes. Platform tuning is value-equal, validated everywhere, and a
valid foreign-platform configuration is a documented no-op. Contradictory tuning
throws. Automatic is omitted and inline remains deferred; Android collapse is
admitted only through the documented Scaffold envelope.

[ADR-0042](adr/0042-native-appbar-large-titles.md) records the audit, ownership and
[executed acceptance](tasks/stage_3_appbar_evidence/large_titles_stage1_2026-10-23/README.md).

### Shared native button hosting in AppBar slots — 25 October 2026

Flutter API verified: the existing complete AppBar, TextButton/TextButton.icon and
all four IconButton constructor/property inventories above were reused against
pinned Flutter 3.47.2 (`d3b14c876900e553bc736ca19295fc09e3853e8e`).
AppBar accepts Widget leading and ordered Widget actions in Flutter; Natively
admits its existing button label grammar and component wrappers, rather than
arbitrary toolbar widgets. Button is Natively-specific, not a missing Flutter
button family. No FilledButton, ElevatedButton or OutlinedButton API is invented.

The seven existing constructors are admitted experimentally in both slots:
Button, TextButton, TextButton.icon, IconButton and its filled/filledTonal/outlined
constructors. Configuration, rich text runs, image-plus-title labels, style, native
state/events and focus use their existing paths. There is no constructor whitelist
in AppBar: compatible future button configurations use the same hosting contract.
Default representable IconButtons remain system items; other configurations use
UIButton customView or Android configured Button action/leading views.

Intentional deviations: native toolbar placement/visibility, intrinsic fitting and
interaction; no arbitrary widget labels or Flutter-painted geometry. iOS overflow
uses an explicit native menu representation of semantic label/image, enabled and
selected state and the current primary callback. It does not preserve composed
visual label layout, background, hover/focus/pressed transitions or long press.
An overflow item with no primary callback is disabled even when its visible
control admits long press. Android uses owner-approved native IF_ROOM overflow
with semantic menu labels/state/current primary callbacks. Its entry is enabled
only when the control is enabled and onPressed is currently registered, including
callback-only updates; visible long-press-only controls remain enabled. Custom visual styling
and secondary control interactions do not transfer. No new overflow subsystem or
aggregate capacity allocation is admitted. Individually
constrained controls do not establish that every configuration fits simultaneously.

Evidence and precise runtime limits: [hosting implementation](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/implementation.md).

Shared IOSButtonConfiguration/IOSButtonStyle/IOSButtonAppearance are owner-approved
experimental Natively extensions, with deprecated aliases preserving icon-button
callers. Owner-approved ADR-0038 C1 retains isolation for shared geometry/background
and interaction styling, while allowing shared/local and component-theme textStyle,
foregroundColor and iconColor to supply content. Child Text style fields and
Icon.color override shared content; explicit iOS foregroundColor takes precedence
over both Icon.color and text/run colors. Clearing resolves the next source.
Omit iOS foregroundColor for separate symbol and label colors. The fresh
[pinned oracle and classification](tasks/ordinary_button_styling_2026-11-05/api-audit.md)
cover this bounded correction. Android keeps its existing Material
style resolution. Existing Flutter parameter classifications are unchanged.

Focused corrections verify native plain/adaptive hosted text-image foreground
(including press/release), explicit style and clearing on iOS 26.4/27.0. The mixed
iOS prominent-item isolation is retained. Native IF_ROOM and constrained leading
resolve the demonstrated Android crowded overlap/wrong-target defect in the
320 dp LTR/RTL real-input fixture. These checks do not establish final owner
visual acceptance, arbitrary narrow/large-text ink containment or live metadata
refresh in an already-open menu. See
[follow-up results and limits](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md).


Hosted IconButton follow-up (2026-10-26): the existing ordinary/filled/filledTonal/
outlined constructors all accept IOSBarItemStyle shared/standalone/prominent in
both AppBar slots. Owner-approved explicit iOS appearance overrides constructor
appearance; Android retains Material constructor styling. This is an existing
Natively extension, not a new Flutter API or a constructor whitelist. The complete
pinned Flutter 3.47.2 classification above is reused unchanged. See
[verified matrix and limits](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/icon-variants-scroll-return-followup.md).

### Independent public button widgets — 26 October 2026

Flutter API verified: the complete TextButton/TextButton.icon and four IconButton
constructor inventories above were rechecked against pinned Flutter 3.47.2
(`d3b14c876900e553bc736ca19295fc09e3853e8e`). Flutter IconButton extends
StatelessWidget; TextButton extends ButtonStyleButton. Neither public class is a
subtype of the other. Natively now independently derives both from NativeControl,
retaining its existing native-control lifecycle rather than Flutter's internal
widget implementation. All existing parameter admission classifications remain.

Owner-approved source incompatibility: IconButton is no longer assignable to
TextButton; use Widget/NativeControl for heterogeneous button references. Existing
constructors and usable inherited properties remain available: ios, style,
onPressed/onLongPress/onHover, focusNode, autofocus, statesController, enabled,
callbacks, child and the native layout/configuration hooks. The readable defaults
onFocusChange=null, clipBehavior=Clip.none and isSemanticButton=true remain; they
do not become new IconButton constructor parameters. IconButton.child exposes
its actual selected icon rather than a private wrapper with an empty Text label.
No additional supported constructor or readable member is removed.

Intentional deviations: experimental native measurement/appearance/interaction,
shared iOS configuration, semantic bar appearance and Natively-specific Button
remain as documented above. This does not claim full Flutter compatibility.
The shared implementation is private; no universal public button base is added.
The separate existing singleton rule now validates effective prominent text
actions as well as icon actions, including on Android without changing its output.
See [characterization, validation and limits](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/public-button-separation.md).


### Android Expressive shape compatibility correction — 26 October 2026

Owner-approved ADR-0042 supersedes the previous Android rounded/stadium button
shape admission. `ButtonStyle.shape` and `shape` arguments to `TextButton.styleFrom`
and `IconButton.styleFrom` remain source-visible for iOS, but are **not admitted
on Android**, including component themes and values produced by copyWith/merge.
A non-null shape property is rejected even if its current state resolves to null.
Use native constructor/style intent for shape; `side` remains an admitted border
override. No other border, color, sizing or iOS appearance field is removed.

Complete pinned inventories above are reused (Flutter 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`); this is an intentional native-ownership
deviation from Flutter's arbitrary configurable button shapes, not full Flutter
appearance compatibility. All seven current constructors retain their APIs.
Legacy generic `Button`'s public status/mapping is a separate unresolved owner
decision; it is not silently converted to an Expressive filled button.

[Migration validation and outstanding gates](tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md).


### AppBar subtitle/alignment admission — 27 October 2026

Flutter API verified: retained full AppBar/Scaffold inventory against pinned
Flutter 3.47.2 (`d3b14c876900e553bc736ca19295fc09e3853e8e`), including the 34
AppBar constructor entries. No missing Flutter parameter is newly inferred or
classified from memory. `AppBar.subtitle`, AndroidAppBarStyle's compact/expanded
alignment fields and AndroidAppBarTitleAlignment are intentional Natively
extensions, not Flutter AppBar parameters or a SliverAppBar compatibility claim.
Existing title, leading/actions, sizing and automatic-navigation classifications
remain unchanged; public leadingWidth remains not admitted.

Subtitle reuses the admitted plain Text/component-wrapper projection, partial
font/color/direction and native automatic wrapping/truncation. It does not admit
RichText, arbitrary toolbar content, Text alignment, exact line counts or forced
newlines. Omitted typography stays native-owned; clearing restores current native
inputs. Android placement tuning has a documented iOS no-op. On supported iOS
releases before iOS 26, subtitle text **and styling** have an explicit
owner-approved no-op, exposed by the existing
measurement context's `supportsAppBarSubtitle`; iOS 26+ uses managed compact and
expanded attributed subtitles. Protocol capability remains independent of OS
availability. This is not a claim of complete Flutter compatibility.

The ADR-0045 hosted AppBar client is covered by the [complete repeated
AppBar/IconButton audit](reports/appbar-avatar-api-audit-2026-11-03.md). Its three
pinned-oracle tests establish only the composition/State/constraint claims named
there; native fitting and appearance are separate evidence.

## Standalone SearchBar — proposed API audit (2026-11-03)

**Planning only. No SearchBar API is implemented or admitted by this audit.**
This is the pre-implementation inventory for the
[Phase 15 roadmap](ROADMAP.md#stage-3-follow-up-standalone-searchbar) and
[existing composition plan](reports/appbar-widget-composition-scope-2026-11-03.md#standalone-searchbar--planning-and-native-mapping-assessment).
ADR-0044 remains authoritative for existing AppBar search. Repeat this entire
audit after implementation and independent validation before any admission or
completion claim; Phase 15 remains open.

Flutter API verified: `material.SearchBar`, its unnamed constructor and all
31 constructor parameters / corresponding public fields, including inherited
`key`, in `packages/flutter/lib/src/material/search_anchor.dart` at the exact
local Git object for Flutter **3.47.2**,
`d3b14c876900e553bc736ca19295fc09e3853e8e` (repository Dart baseline **3.13.2**).
[Pinned public source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/search_anchor.dart).
The installed SDK is newer; it was not used as this inventory's oracle and no
Flutter fixture was executed. The baseline class extends StatefulWidget;
`createState` and inherited Widget diagnostic/identity members add no separate
SearchBar configuration properties. `SearchAnchor`, `SearchController`,
`SearchBarTheme` and `SearchViewTheme` are not admitted by naming this widget.

**Proposed admission** below means an approval candidate, never “admitted now.”
**Deferred** names a concrete native path and later Phase 15 search-input or
affordance slice; it is outside the initial standalone-entry slice.
**Not admitted** means the complete Flutter property has no approved mapping;
a similar static native setter alone is insufficient. No unaudited remainder is
implicitly supported. The classifications apply to the owning constructor;
the proposed entry-only constructor deliberately has a smaller surface.

| Pinned parameter / public property (type; default) | Classification | Mapping, reason or explicit deviation |
| --- | --- | --- |
| `key` (`Key?`; null, inherited) | Proposed admission | Ordinary Element identity and compatible State/native-entry retention. No new key semantics. |
| `controller` (`TextEditingController?`; null creates an internal controller) | Proposed admission, narrowed | Require the existing `AppBarSearchController`, a TextEditingController subtype, explicitly owned/disposed by application State. Reuse query/value/events and open/close; no implicit controller or second SearchController. Full Flutter optional-controller source compatibility is not proposed. |
| `focusNode` (`FocusNode?`; null) | Deferred — Phase 15 search-input configuration | Existing Phase 13 focus attachment and native first-responder/editor focus provide a path, but the entry is not the active editor. Define attachment, native activation and observable focus against the existing search owner before exposing it; do not focus the idle entry as a second editor. |
| `hintText` (`String?`; null) | Proposed admission | Reuse owner hint for entry and active editor; compatible updates and clearing restore each current native hint behavior. Borrowed entry inherits it. No Flutter hint layout/animation promise. |
| `leading` (`Widget?`; null) | Not admitted | Arbitrary widget composition inside the native search control has no approved mapping. Android's default native magnifier is present even though Flutter's omitted leading is null. Native icon selectors would be a separate, narrower proposal, not this Widget property. |
| `trailing` (`Iterable<Widget>?`; null) | Not admitted | Native entry menus and active-editor clear/cancel controls do not accept an arbitrary widget iterable with Flutter layout/gesture semantics. ADR-0045 toolbar hosting does not admit search internals. A later native affordance assessment needs its own scope. |
| `onTap` (`GestureTapCallback?`; null) | Deferred — Phase 15 search-entry affordances | Native SearchBar click / UIKit entry activation delegate supplies a concrete activation event. Define user activation versus programmatic open, disabled state and ordering first. Do not conflate completed `onActiveChanged` with tap or expose Flutter's inline-editor tap contract unchanged. |
| `onTapOutside` (`TapRegionCallback?`; null) | Not admitted | Flutter TapRegion membership and PointerDownEvent delivery do not map to native modal dismissal. Native outside dismissal remains owned by the platform; no parallel pointer-region detector. |
| `onChanged` (`ValueChanged<String>?`; null) | Proposed admission | Existing active-editor user-query event; controller updated first, no programmatic echo, current callback after retained updates. Not a callback from a second entry editor. |
| `onSubmitted` (`ValueChanged<String>?`; null) | Proposed admission | Existing native editor submission; no automatic navigation, query clearing or dismissal added. |
| `constraints` (`BoxConstraints?`; theme then 360 minimum / 800 maximum width, 56 minimum height) | Proposed admission, native sizing deviation | Ordinary Dart parent/child constraint contract plus native intrinsic entry measurement. Null uses native information, not Flutter SearchBarTheme or copied constants; invalid constraints fail clearly. No native ownership of structural layout. |
| `elevation` (`WidgetStateProperty<double?>?`; theme / 6) | Not admitted | MDC has native elevation; UIKit has no equivalent SearchBar elevation/state contract. Arbitrary Flutter state resolution and Flutter's shadow metrics are not approved. Native component elevation remains a default, not an accepted parameter ignored on iOS. |
| `backgroundColor` (`WidgetStateProperty<Color?>?`; theme / surfaceContainerHigh) | Not admitted | Native MDC tint and UIKit bar/field backgrounds are different surfaces with different materials/state handling. No approved complete WidgetStateProperty mapping. Static native overrides require a narrower API decision and clearing/theme tests. |
| `shadowColor` (`WidgetStateProperty<Color?>?`; theme / shadow) | Not admitted | No equivalent cross-platform native search shadow/state contract; do not custom-render Flutter shadows. |
| `surfaceTintColor` (`WidgetStateProperty<Color?>?`; theme / transparent) | Not admitted | Flutter's elevation/surface-tint model is not UIKit material or MDC native component ownership. Do not accept it as a silent no-op. |
| `overlayColor` (`WidgetStateProperty<Color?>?`; null / theme and InkWell feedback fallback) | Not admitted | Flutter InkWell hover/focus/pressed overlay is not the native SearchBar/editor feedback contract. Native state feedback remains platform-owned. |
| `side` (`WidgetStateProperty<BorderSide?>?`; theme / no side) | Not admitted | MDC stroke exists, but UIKit SearchBar has no equivalent arbitrary per-state border contract. No custom border rendering or partial WidgetStateProperty acceptance. |
| `shape` (`WidgetStateProperty<OutlinedBorder?>?`; theme / StadiumBorder) | Not admitted | Arbitrary Flutter OutlinedBorder is not an approved native search shape. MDC's native outlined/centered styles are alternatives to assess separately; do not override UIKit's material geometry. |
| `padding` (`WidgetStateProperty<EdgeInsetsGeometry?>?`; theme / horizontal 16) | Not admitted | This controls Flutter internal icon/editor layout by state. Dart may position the whole native entry with existing Padding; it does not own native search internal spacing. |
| `textStyle` (`WidgetStateProperty<TextStyle?>?`; theme / bodyLarge, onSurface) | Not admitted | Full stateful Flutter text styling of the inline field has no approved native entry/editor mapping. Reuse the intentionally differently named, active-only `queryTextStyle` subset instead; it is not this property's implementation. |
| `hintStyle` (`WidgetStateProperty<TextStyle?>?`; theme / textStyle fallback then bodyLarge, onSurfaceVariant) | Not admitted | No complete stateful hint/entry/editor typography contract. Native hint traits and their theme clearing remain defaults; queryTextStyle does not style idle hints. |
| `textCapitalization` (`TextCapitalization?`; theme / none) | Deferred — Phase 15 search-input configuration | Existing Phase 13 input-trait mapping to UIKit autocapitalization / Android input flags is a concrete path for the active editor. Search-specific precedence, updates and retained composition must be validated separately. |
| `enabled` (`bool`; true) | Proposed admission, explicit scope | Owner false disables native entry activation and active-editor input without clearing query/results or becoming a close command. Entry-only false gates that affordance only. Native disabled focus/IME behavior requires proof; do not promise Flutter opacity or blur behavior. |
| `autoFocus` (`bool`; false) | Deferred — Phase 15 search-input configuration | Existing native open/first-responder path is the candidate. Decide whether mounting requests activation and how native presentation readiness supplies focus without a new queue. Initial standalone candidate never activates on mount/rebuild; do not add Flutter TextField's differently spelled `autofocus`. |
| `textInputAction` (`TextInputAction?`; null / keyboard-dependent TextField default) | Deferred — Phase 15 search-input configuration | Reuse Phase 13 native return/IME-action mapping on the single active search editor, then define search submission versus traversal. Initial search keeps its existing native Search action; do not silently accept traversal actions as Search. |
| `keyboardType` (`TextInputType?`; null / text) | Deferred — Phase 15 search-input configuration | Phase 13 UIKit keyboard traits / Android input flags provide a concrete path, but their search-field interaction, action precedence and supported combinations need validation. |
| `scrollPadding` (`EdgeInsets`; all 20) | Not admitted | Flutter scroll-into-view geometry for the inline editable is not native modal/editor keyboard avoidance. No second keyboard inset consumer or forced entry scrolling. |
| `contextMenuBuilder` (`EditableTextContextMenuBuilder?`; default platform context menu where supported, otherwise adaptive toolbar) | Not admitted | Flutter EditableText callbacks and custom selection overlays have no approved native search mapping. UIKit/Android own selection/menu actions; preserve native menus. |
| `readOnly` (`bool`; false) | Not admitted | A nonediting entry that opens an editor is not Flutter's selectable read-only inline field. No verified full search-editor read-only/selection/keyboard mapping is established; `enabled` is not a substitute. Native control availability alone does not justify admission. |
| `smartDashesType` (`SmartDashesType?`; enabled) | Not admitted | As in the existing Phase 13 audit, UIKit exposes the trait but Android lacks an equivalent independent native switch. No approved cross-platform/no-op contract; preserve native search defaults without exposing this property. |
| `smartQuotesType` (`SmartQuotesType?`; enabled) | Not admitted | Same independent-native-trait gap as smartDashesType. An intentional iOS-only trait with Android no-op would require a separate approved, documented/tested contract, not an invented omission here. |

Intentional deviations: a native content entry activates the existing native
search presentation rather than editing in place; required narrowed controller,
native intrinsic/default styling, separate entry/editor surfaces and the enabled
scopes above. Android/iOS appearance and transitions need not match each other
or Flutter. Neither platform's native default magnifier/hint alignment is an
invented baseline `leading` or `textAlign` parameter. There is no `textAlign`,
`hideNavigationIcon`, `entry` or `placement` parameter in the pinned Flutter
SearchBar constructor.

Natively-only proposed inputs on the owning constructor reuse **existing**
AppBarSearch contracts: `Widget? results` / `Widget Function(BuildContext,
String)? resultsBuilder` (exactly one), `TextStyle? queryTextStyle` (existing
active-only subset), `ValueChanged<bool>? onActiveChanged`, and
`bool retainResultsOnClose = false`. Existing hint/query/change/submit/controller
behavior is reused to the extent proposed above; no new search engine is implied.
`SearchBar.entry` is a Natively-only proposed constructor with required
AppBarSearchController controller and only key/constraints/enabled, borrowing
the exact same-page owner. No duplicate visible entry is allowed; AppBar search
must explicitly select its existing `entry: none` for a body reference. Existing
AppBar.search defaults, all entry/placement combinations and construction-only
entry policy remain unchanged. Exact signatures, enabled scope, association,
native-capability/wire and runtime decisions still need the approvals listed in
the composition plan.

Deferred, separately: focusNode, onTap, textCapitalization, autoFocus,
textInputAction and keyboardType in the named later Phase 15 search slices.
Not admitted, separately: leading, trailing, onTapOutside, all ten stateful
visual/style properties, scrollPadding, contextMenuBuilder, readOnly,
smartDashesType and smartQuotesType. There are **seven proposed-admission**,
**six deferred** and **eighteen not-admitted** baseline parameters, totaling 31.
No standalone conformance/native/input/accessibility/lifecycle tests ran in
this documentation task. Their required independent evidence and precise bounded
probes are specified in the composition plan; existing AppBar evidence is reused
only for unchanged mechanisms. No SUPPORTED_SURFACE status changes are authorized.

## MenuAnchor declaration/controller subset — ADR-0047, 4 November 2026

Flutter API verified: MenuAnchor (19 constructor parameters), MenuController's
complete relevant public surface, MenuItemButton (17 parameters plus enabled and
26 styleFrom parameters), CheckboxMenuButton (15 parameters plus enabled), and the
complete IconButton/TextButton/Button and alternative popup-menu inventories.
Flutter baseline: **3.47.2 / Dart3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The
[original complete inventory](tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/baseline-audit.md)
and [corrected approved classification](tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-surface.md)
classify every parameter/member; CheckboxMenuButton is StatelessWidget in Flutter
and has enabled. No leadingIcon or semanticsLabel parameter is invented for it.

Ordinary button nativeMenu extensions are removed completely. Constructor spelling
for the approved subset is verified; open() intentionally omits Flutter's optional
position parameter. The restricted native row declarations do not claim Flutter
State/rendering subtype parity, arbitrary Widget content, full styling, overlay
layout or custom gesture/focus policies. Checked state is application controlled;
native owns check drawing. Null callbacks disable ordinary triggers and rows.

Intentional deviations: asynchronous native entry/completion observation; disabled
trigger requests refused; native sizing/placement/motion/AX; close-on-selection;
flat declarations with closeChildren no-op; UIKit native wrapper/extra activation
from automatic More only; AppCompat automatic overflow differs from Compose
Expressive. Initial iOS availability is17.4+;16–17.3 reports capability0 and
requires an application alternative before constructing an anchor. This does not
claim Flutter runtime parity or change the framework minimum OS. See
[the current public availability contract](NATIVE_MENUS.md).

AppBar button capability 4 uses the system item's own UIKit menu. The
existing `MenuAnchor` constructor and row parameters keep their admitted
mapping. On this trigger a nonnull `onPressed` enables user activation,
and native menu rows dispatch their current callbacks. The trigger callback
and root lifecycle callbacks are unused, `isOpen` stays false, and attached
`open()` and `close()` throw `UnsupportedError`. Controller-driven
triggers keep their existing contract.

`MenuAnchor.toolbar` is a Natively-only additive constructor, absent from the
pinned Flutter class. It accepts `key`, required `builder`, `enabled` and
required `menuChildren`. The builder receives a nullable activation callback
and configures the trigger through the returned `IconButton`, `TextButton`,
`FilledButton`, `OutlinedButton`, or `ElevatedButton` through its native AppBar
mapping. The callback is null when disabled. The builder is distinct from the
ordinary Flutter-shaped `MenuAnchor.builder`, which receives a controller and
child. The existing 19-parameter Flutter constructor audit and the controller,
row and button classifications remain unchanged.

A bounded 8 November amendment adds experimental
`static bool MenuAnchor.isSupported(BuildContext context)`. This is explicitly a
**Natively extension**, absent from the pinned Flutter MenuAnchor and
MenuController sources. The complete 19-parameter constructor/member audit was
rechecked against that pinned source; no existing classifications change. The
query exposes the existing base availability decision and does not promise all
menu composition capabilities. See the [implementation and checks](tasks/native_menu_capability_query_2026-11-08/README.md).
A fresh pinned Flutter oracle verifies the disabled button, enabled getters and
checked-callback baseline only. It is not proof of native presentation equivalence.
[Results and remaining gates](tasks/app_bar_native_menu_2026-11-03/implementation/README.md)
keep experimental implementation separate from cross-runtime acceptance and Phase15.

### MenuItemButton styling amendment — 5 November 2026

Owner-approved ADR-0047 S1–S3 admits `style: ButtonStyle?` as a bounded experimental
native projection. The [complete decision-specific audit](tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md)
accounts for all17 MenuItemButton parameters, enabled/members,26 styleFrom inputs,
25 ButtonStyle fields/methods and8 WidgetState values against the same pinned
3.47.2 baseline. It supersedes earlier menu-row style exclusions only. Android
projects six property groups; UIKit projects image tint only. Other valid existing
ButtonStyle properties have documented contextual no-op behavior. This is not full
Flutter menu rendering, state/theme merging, focus or styleFrom compatibility.
Checkbox/Submenu public styling is unchanged. See [exact mapping/defaults/clearing](NATIVE_MENUS.md#menuitembutton-styling--approved-experimental-subset).

### Explicit destructive MenuItemButton intent — 6 November 2026

Owner-approved ADR-0047 DSTR1 adds experimental `destructive: bool = false` as a
**Natively-specific extension**. It is not present in pinned Flutter3.47.2's17-entry
MenuItemButton constructor or relevant public members. The complete S1 audit
above remains the baseline classification; none of its omitted Flutter parameters
is newly admitted. Descriptor/capability5 and the native public mappings are in
[the approved bounded amendment](tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/proposed-amendment.md).
This does not imply Flutter role semantics, custom menu rendering or full parity.

### Native control sizing amendment — 7 November 2026

ADR-0038 C2 admits independent explicit local minimumSize/fixedSize/maximumSize,
visualDensity and tapTargetSize for standalone configured buttons, including with
IOSButtonStyle. Component-theme geometry remains isolated with that override.
The complete existing ButtonStyle (25), styleFrom (29), IconButton constructors
and IOSButtonStyle inventories above retain their other classifications. Hosted
AppBar/toolbar precedence remains unchanged. Rebuilding with a field omitted
clears its override; copyWith(null) keeps existing copy semantics.

Sizes constrain native visible fitting; padded targets reserve interaction space
independently, constrained by the parent. Explicit sizes do not require a target
request. The pinned Flutter oracle verifies fixed-32 paint with padded-48 versus
shrinkWrap-32 allocation; UIKit/Material native fitting evidence independently
verifies the native mapping. TextField.tapTargetSize and the iOS precedence
amendment are intentional Natively extensions, not Flutter API parity claims.
See [contract, complete examples and evidence](tasks/native_control_sizing_2026-11-07/README.md).


### Decorative native Back indicator — 7 November 2026

Owner-approved IOSAppBarStyle.backIndicatorText is a Natively extension, not a
Flutter AppBar parameter. The existing complete 34-entry pinned AppBar audit is
reused and rechecked; no constructor/property classification is broadened by this
extension. All five IOSAppBarStyle constructor fields/readable properties are
accounted for: actionGroups (existing native grouping), largeTitleDisplayMode
(existing native display preference), leadingSupplementsBackButton (existing
supplementary native item contract), backButtonTitle (existing predecessor/history
semantics), and backIndicatorText (new decorative current-route native indicator).
Equality/hash include all five. Null clears the owned override; empty requests
arrow only. Android intentionally omits this iOS-only extension. It does not add
Flutter-compatible Back-count semantics or change centerTitle precedence.

Flutter API verified: complete AppBar inventory retained from the linked
[34-entry audit](tasks/app_bar_center_title_2026-11-03/api-audit.md); no new Flutter
parameter is claimed. Flutter baseline: 3.47.2 / Dart 3.13.2, framework
 d3b14c876900e553bc736ca19295fc09e3853e8e. Intentional deviations: decorative
indicator extension, native title fitting/placement and native accessibility
(UIKit announces Back, not the count). Existing deferred/not-admitted AppBar
parameters remain separately classified in that inventory.

## Native sheet configuration — 19 November 2026

Verified against Flutter 3.47.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart 3.13.2, using the
pinned Git object rather than the installed SDK's moving checkout. That source
has no NativeRoute, NavigationPage, NativePageRoute or NavigationPresentation
class. These are Natively-specific APIs, not Flutter bottom-sheet compatibility.

Complete touched constructor/property inventory:

| API | Admitted experimentally |
| --- | --- |
| NativeRoute | path, builder, name, presentation, guard, routes; unchanged except the expanded presentation value |
| NavigationPage | key, location, configuration, builder, presentation |
| NativePageRoute | builder, settings, presentation; one-use Route lifetime |
| NavigationPresentation | page, modal, sheet(ios, android), kind, ios, android, isSheet, hasOptions; platform option constructors own immutable list storage |
| AndroidSheetStop | content, full, height, fraction, kind, value; immutable value equality and opening selection through the Android options |
| Navigator capability methods | supportsAndroidSheetStopsOf, supportsIOSSheetContentDetentOf; Natively extension for native host availability |
| IOSSheetDetent / IOSSheetOptions | Every constructor and property is classified in the [iOS option table](NATIVE_SHEETS.md); native system/custom detents and initial-only preferences |
| AndroidSheetState / AndroidSheetOptions | Every enum state, constructor and property is classified in the [Android option table](NATIVE_SHEETS.md); native stable states and initial-only preferences |

The complete inherited Route, RouteSettings and Navigator inventories retain
[their navigation audit classifications](tasks/phase_14_api_audit.md), including
its later admission amendments. The pinned Route constructor still has settings
and requestFocus: settings is admitted; requestFocus is not admitted by this
change. No Flutter Overlay, animation, ModalBottomSheetRoute,
showModalBottomSheet or DraggableScrollableSheet contract is introduced.

Live sheet controllers/callbacks and retained-route option changes are deferred
to a separately reviewed update lifecycle. Nonmodal/persistent sheets, arbitrary
Android detents and Dart custom-detent resolvers are not admitted. Platform
positions use native measurement and gestures. The pinned source exposes
`DraggableScrollableSheet.snapSizes` with its own Flutter scroll ownership and
`ModalBottomSheetRoute` with its own Overlay transition. This work does not
change either API's compatibility classification. The guide records platform
availability, native fallbacks and all intentional exclusions.

### Semantic theme value audit — 19 November 2026

ADR-0054 and [the complete role/helper inventory](tasks/framework_theming_2026-11-19/PLAN.md#complete-colorscheme-role-inventory)
classify the complete Flutter 3.47.2 ColorScheme surface: all 49 role properties
and corresponding constructor/fromSeed/copyWith parameters are admitted value
semantics, with brightness, equality/hash, nine DynamicSchemeVariant values and
contrastLevel. Preset factories, fromSwatch, fromImageProvider, lerp and of remain
explicitly deferred to their named subsystems; Diagnosticable/debugFillProperties
are not admitted. No missing member is implicitly classified as unsupported.
The source oracle covers 288 light/dark/variant/contrast/seed cases; it uses pinned
3.47.2 library source under the installed test engine, not a complete pinned UI
runtime. ThemeData's earlier full inventory remains authoritative except that
colorScheme and iconButtonTheme now join its admitted immutable values.
Theme's colorSchemeOf/iconButtonThemeOf are documented Natively granular helpers.
The native consumer matrix remains in progress; value API admission is not a claim
of complete Material ThemeData compatibility or universal native recoloring.

## Shared NavigationBar badge and UIKit paint

ADR-0060 adds the Natively-specific `NavigationBarThemeData.badgeAppearance`
and `NavigationBarThemeData.ios` fields. Flutter 3.47.2 supplies the component
theme lookup and value semantics. The shared value maps directly to native
badge paint and the UIKit value uses the existing platform appearance
fields. The setter does not alter the app color scheme.
[Exact API and example](NAVIGATION_BAR_THEME.md).

### Label and icon button platform styles — 3 December 2026

Pinned Flutter 3.47.2 exposes shared ButtonStyle. The separate nullable
`ios` and `android` inputs are Natively extensions. This amendment supersedes
earlier shared-content and shared-geometry precedence wherever an active
platform branch is selected. TextButton, FilledButton (including tonal),
OutlinedButton, ElevatedButton, IconButton, their named constructors and
their corresponding component themes accept Android ButtonStyle. Existing
ButtonStyle property, constructor, styleFrom and native capability inventories
remain applicable. This changes style-source selection, not the admitted
Material properties or native host ABI. Generic Button has a distinct native
contract outside those Material families.

The Natively-specific `IOSButtonStyle` additionally supports `Size? visualSize`
and `Size? minimumTapTargetSize` for standalone button geometry. These fields
reuse the configured button's existing visual insets and interactive frame.
The pinned Flutter 3.47.2 ButtonStyle inventory and Android mapping are unchanged.

#### Independent content inset adjustment

The ScrollView, BoxScrollView, ListView, GridView and SingleChildScrollView
constructor inventories above retain their existing classifications against
Flutter 3.47.2 (d3b14c8769). The nullable contentInsetAdjustmentBehavior
on each constructor is an additional UIKit option (ADR-0017), absent from
the pinned Flutter API. It does not change primary or explicit padding.

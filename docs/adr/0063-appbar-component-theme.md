# ADR-0063 · AppBar component theme

Status: existing-style scope approved in coordinating review on 27 November 2026.

`ThemeData.appBarTheme` is a non-null `AppBarThemeData` and defaults to
empty data. `AppBarTheme.of` resolves the nearest local `AppBarTheme.data`,
even if it is empty, before the application fallback. Use one inherited Theme
aspect. The value participates in equality, hashing and `copyWith`. Null
`copyWith` arguments retain a value. A replacement containing an omitted
field clears it.

`AppBarThemeData` supplies the existing `centerTitle` and `toolbarHeight`
options. Its `AndroidAppBarThemeData` supplies `titleAlignment`,
`expandedTitleAlignment`, `startPadding` and `endPadding`. The two padding
sides resolve independently. For compact alignment, choose the explicit
AppBar Android alignment, explicit AppBar centerTitle, scoped Android
alignment, then scoped centerTitle. This preserves a bar's ability to
override an application default. An omitted value leaves host defaults
in place. `toolbarHeight` applies in standard Android static geometry.
A theme height is inert in expanded and UIKit presentations. Explicit
instance height keeps its existing validation.

Shared title placement uses the current AppBar content capability. On
older hosts, a theme placement that cannot be expressed leaves native
placement in place. The existing diagnostics for explicit instance
requests are retained. Android padding follows ADR-0042 capability 6.
The mounted and measured toolbar share the same resolved style values.
There is no mutation or measurement format change.

`IOSAppBarStyle.actionGroups` refers to page action keys.
`leadingSupplementsBackButton` changes route navigation behavior.
`backButtonTitle` and `backIndicatorText` are page content. The only
`largeTitleDisplayMode` choice is already implied by an expanded
`titleSize`. `AndroidAppBarStyle.collapsingSize` confirms the explicit
title size. These declarations stay on the bar alongside title, subtitle,
leading, actions and Search. This theme does not select a title mode,
create a native owner or change collapse, Back or Search.

This uses the lookup and data shape in Flutter 3.47.2 / Dart 3.13.2,
revision `d3b14c876900e553bc736ca19295fc09e3853e8e`.
[Flutter AppBarTheme](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar_theme.dart).

## Explicit paint and native label styles

The bounded paint and typography values were approved in coordinating review
on 27 November 2026. `AppBar` and `AppBarThemeData` each accept optional
`backgroundColor`, `foregroundColor`, `shadowColor`, `titleTextStyle` and
`subtitleTextStyle`. The last field is a Natively extension. The label style
subset uses color, family, size, weight and italic. Its other properties have
no native label mapping. A composed title remains app-owned content and can
style its descendants explicitly.

For each label's color, choose explicit child Text color, explicit AppBar
label style color, explicit AppBar foreground, inherited label style color,
inherited foreground, then the existing semantic or native default. Apply
that choice independently to title and subtitle. Explicit child typography
wins field by field, then the AppBar label style, then the inherited label
style. An omitted metric uses the current native typography. Search editor
colors, composed title descendants, explicit native bar item styles and
disabled item feedback keep their own owners.

Bar surface, foreground defaults for ordinary native controls and shadow
use explicit instance values, then the resolved component theme, then the
existing platform semantics. Android uses the retained Toolbar/AppBarLayout,
CollapsingToolbarLayout scrim and native label, up and hosted-action
defaults. UIKit uses the owning UINavigationItem's supported native
appearance variants and the existing active-route tint. Per-item appearance
composes with the existing Back indicator and returns to the same captured
base on clear. Use real native fill/shadow setters only where observable on
the tested backing. UIKit material remains UIKit-owned. Elevation changes
and scroll-linked elevation are outside this contract.

Paint capability 1 is optional and uses symbols
`natively_ios_app_bar_paint_version` and `natively_android_app_bar_paint_version`.
An AppBar's `appBarPaint` string carries a JSON array of exactly four entries,
`[1, backgroundARGB, foregroundARGB, shadowARGB]`. Each color is null or an
unsigned 32-bit integer, and at least one must be present. Reject booleans,
fractional numbers, overflow, unknown versions and malformed arrays before
applying the batch. Property removal restores defaults. A missing or unknown
capability keeps the same previous paint payload. Existing typed title and
subtitle properties and measurement records carry label styles only when
the host supports that projection. No paint data enters native measurement.

On iOS 26 and later, keep the existing native scroll-edge background
for expanded large-title bars. On stock iOS 27 an opaque color on that
edge made the drawn title disappear despite its continued accessibility
presence and unchanged layout. Paint the standard/compact variants and
ordinary routes through their existing native appearance. Derived nil edge
appearances keep the equivalent transparent background when applying
label styles or supported separator paint.

On Android, the explicit background sets the Toolbar/AppBarLayout surface
and the active collapsing content scrim. Omitting it recovers the current
semantic surface and surfaceContainer roles or MDC defaults. Outline
shadow colors use the public View setters on API 28+. They affect outline
paint only when platform geometry and elevation already produce a shadow.
A parent-only tint update reuses retained native items and does not
expect those items to occur in detached control preparation.

## Standard Android elevation

Coordinating review approved `AppBar.elevation` and
`AppBarThemeData.elevation` for a standard static Android Toolbar.
The nonnegative logical dp value is explicit on the bar first, then
comes from the chosen component theme. Zero is an explicit level.
Omission or removal restores the current native toolbar elevation.

The Android paint export returns 2 and adds an optional `appBarElevation`
double to an AppBar. Validate a finite nonnegative value convertible to a
finite Android pixel Float. Version 1 retains the existing paint tuple
and omits elevation. A missing capability omits both. UIKit remains at 1.
Expanded, scroll-linked, Search and custom leading hosts retain native
elevation. Measurement records and the paint tuple are unchanged.

The existing static AppBar view casts the native shadow from its native
bounds. Elevating the inset Toolbar child drew an interior shadow cut off
at the bar edge. During the override the inner Toolbar casts no second
shadow. Clearing restores its current stock elevation and the AppBar's
original outline provider. Retained standard Toolbar background shapes
receive explicit paint as fill, which also works with a transparent
stock shape. Clearing restores its stock fill and theme tint.

The stock Expressive MaterialToolbar on API 37 returned a transparent
outline color, so 14 dp produced a visible shadow only with an explicit
shadow color. The public Natively fixture reproduced that default.
At 14 dp and with a red outline, it drew 34,000 red-biased pixels below
the stable header. A pushed route with explicit zero produced none,
and Back restored the same shadow. Live zero and removal also cleared
it. Clearing both colors restored the transparent defaults without
requiring a route transition.

## Native scroll-linked elevation

Coordinating review approved Android's scroll-linked mapping on
28 November 2026. `AppBar` and `AppBarThemeData` accept a finite
nonnegative `scrolledUnderElevation` in logical pixels. An explicit
value, including zero, wins over the nearest component default.

The existing Android medium or large AppBar envelope applies the
requested value with MDC's public target elevation. It uses the one
visible primary vertical scroll view already admitted for nested
scrolling by the Scaffold. The envelope supplies the native lift target
and keeps the native state transitions and resting elevation. When the
target or declaration disappears, release the explicit target and
restore the previous native lift policy and state-list animator. Search,
the standard toolbar, other unsupported compositions, UIKit and earlier
hosts retain their defaults. Static `elevation` remains independent.

Android AppBar paint capability 3 adds one optional
`appBarScrolledUnderElevation` property. The paint tuple and intrinsic
fitting format stay unchanged. The adapter does not replay offsets,
observe Dart notifications, or animate a second elevation value.

## Native toolbar item defaults

Coordinating review approved the bounded native item defaults on
28 November 2026. `AppBar` and `AppBarThemeData` accept `iconTheme`,
`actionsIconTheme` and `toolbarTextStyle`. `IconThemeData` admits logical
size and color for a projected native glyph, using the existing typed
button fitting and projection. For a leading icon use the overall bar
value then the component overall value. For a trailing icon use the
bar action value, component action value, then that resolved overall
value. Each selected theme is a whole value. Omitted fields leave their
ordinary defaults. Explicit child and component button styles still win.

`toolbarTextStyle` supplies native font family, size, weight, italic and
color defaults to plain hosted labels. The bar's declaration wins over
the component declaration. Explicit child text and button styles win over
the bar defaults. The title, subtitle, Search, composed children, native
Back and overflow labels retain their own styling. The value does not
introduce a general inherited IconTheme or new variable glyph, shadow,
opacity or text-scaling fields.

The existing native AppBar slot supplies a scoped dependency to button
configuration. This lets a retained item adopt a new default without
changing its native representation. UIKit system items continue to use
native images and tint. A hosted prominent label recognizes supplied
foreground as authored so its native default white does not obscure it.
Android's native menu uses existing glyph and configured button projection.
No native capability, measurement format, or mutation field is added.

## Ordinary page status icon contrast

Coordinating review approved the bounded status preference on
28 November 2026, conditional on the ordinary route and window default
probes. `AppBar` and `AppBarThemeData` accept `statusBarIconBrightness`.
A bar value wins over the nearest component value. Null leaves the
platform's current status icon contrast. The two values name the icon
brightness on both platforms. This scope covers the foreground only.

The preference is eligible for the one full-window ordinary page
Navigator under the generated root. It follows the visible committed
page and clears on removal or cover. A page with Search and a nested,
paired, ambiguous or modal presentation retains the existing platform
owner. Android keeps one Activity writer for stock system bar defaults
and any explicit status icon override. The lower bar keeps the Activity
default. UIKit's root delegates to the existing navigation controller,
which delegates to the current route. Removal and Back expose the next
native preference. Nothing is written to a different window.

The Android implementation advertises optional status icon capability 1
only after its application root opts in, on the existing API 30+
window appearance path. UIKit admission awaits the production root run. The one optional mounted
`appBarStatusBarDarkIcons` Boolean denotes dark icons when true. Null
removes the opinion. Earlier SDKs, earlier generated roots, and hosts
without the optional capability retain their prior appearance. Existing
measurement records and navigation commands remain unchanged.

## Android compact Scaffold surface

A direct standard Android AppBar without Search paints its Scaffold top slot,
including the consumed top and physical side safe-area insets. Stock MDC
1.14.0 Expressive uses a full-width AppBarLayout surface behind an inset
Toolbar. Its control row starts below the status inset and retains the
Toolbar's native 4 dp end margin. The matched FreshLine portrait probe found
the same stock control bounds but a smaller painted surface in Natively.

Scaffold owns the slot and its safe-area consumption. The AppBar's Dart leaf
adds those insets to its outer bounds and still measures the row at the safe
width. The existing Android AppBar view paints the complete slot and insets
its native children. Explicit and semantic colors paint once. With neither,
Android resolves the active AppBarLayout background. Control padding, native
margins, direction, input, status-icon policy and the size of the slot
reserved by Scaffold keep their existing owners. Body underlap remains
independent of the bar's paint. Search, collapsing bars, indirect top
widgets and UIKit keep their existing containment.

The optional Android edge-surface capability 1 admits one nullable mutation
property carrying the three logical insets. Earlier hosts keep the existing
SafeArea slot and receive no new property. Native row fitting and environment
packets are unchanged.

### Explicitly transparent UIKit background

For a requested zero-alpha background the route clears the navigation bar
material and its implicit hairline, retaining an explicit shadow. On iOS 26+
it hides only the associated top scroll edge effect and restores that effect
when the request or association ends. UIKit still owns the bar controls,
gestures, content insets and edge association. A nil background retains the
native material. This refines existing paint without changing the wire.

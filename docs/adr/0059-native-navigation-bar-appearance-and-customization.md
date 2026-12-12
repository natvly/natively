# ADR-0059: Native NavigationBar appearance and customization

**Android capabilities 2 and 3, iPadOS customization capability 14, and
independent UIKit badge appearance capability 1 and iPadOS placement
and section visibility capability 16 approved for
implementation under coordinating review, 2026-11-26.**

## Android scoped appearance

Use the existing `NavigationBarThemeData` in both compositions. Add a
nullable `android` field of type `AndroidNavigationBarAppearance`.
Keep the current bar properties and their precedence. The proposed
platform value has the following optional fields.

| Field | Type and semantics | Native mapping |
| --- | --- | --- |
| `indicatorShape` | `OutlinedBorder` restricted to a fill-only `StadiumBorder` or `RoundedRectangleBorder` with finite, circular corner radii. `mirrorIndicatorShapeInRtl` opts into mirroring. | Existing MDC indicator with a native `ShapeAppearanceModel`. Stadium uses a 50 percent relative corner size. |
| `rippleColor` | `WidgetStateProperty<Color?>` resolved for selected and ordinary items in pressed, focused, hovered and idle priority. A null result uses the corresponding stock color. | The pinned MDC indicator constructs a bounded `RippleDrawable` with the supplied `ColorStateList`. Its shipped selector uses the selected, pressed, focused and hovered Android states. |
| `activeLabelStyle`, `inactiveLabelStyle` | Finite label roles `small`, `medium`, `large`, using MDC's Material typography resources. | The stacked and horizontal text appearance setters take resource IDs. MDC applies its font scaling policy, item geometry and active emphasis. |
| `labelColor`, `iconColor` | `WidgetStateProperty<Color?>` resolved for disabled, selected and ordinary items. A null result leaves the existing color or palette role. | Existing icon and label tint lists. |
| `iconSize` | One positive finite logical size for the bar. Conversion must fit native pixels. | `setItemIconSize`; selected and ordinary assets keep the same native slot. |
| `shadowColor` | `Color` for Android's elevation shadow on API 28+. Earlier Android keeps the native elevation and shadow color. | Both native outline shadow colors. Material elevation, outline, clipping and the surface overlay keep their own behavior. |

Preserve ambient Material defaults, app semantic palette and explicit
legacy bar properties when the platform value is omitted or cleared.
Apply styles to the existing retained view in the same path used by
`NavigationBarAppearance`. Dart owns declarations and resolves finite
state inputs. MDC and Android own gestures, state transitions and drawing.
The host validates every field before applying any mutation. Native
label appearance must be applied before the existing final label tint
list. Reconfiguration must preserve selection, focus, menu items and badges.

The proposed Android-only capability advances from 1 to 2 through
the existing `natively_android_navigation_bar_options_version` export.
Option payload version 2 adds one optional `androidAppearance` object to
the existing version 1 fields. Its shape, finite state tuples, typography
role names, icon size and unsigned ARGB inputs are typed data.
The v1 reader and writer keep their exact existing fields and semantics.
On older Android hosts the platform appearance value leaves existing
appearance available. Validate the declaration before this fallback.
UIKit retains its current options bytes. The FFI spec defines the v2
validation and fixed tuple order. Each label preset maps to MDC 1.14.0's
`TextAppearance.Material3.LabelSmall`, `LabelMedium` or `LabelLarge`
resource, as confirmed in the pinned AAR. Runtime rendering, press,
focus and partial reset remain verification requirements.

The Flutter audit uses 3.47.2 and Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. This proposal gives
Natively-specific access to native behavior. It does not reproduce
Flutter's arbitrary shape painting, arbitrary Dart text styles, stateful
icon sizes, per-state layout, or elevation overlay. The existing pinned
constructor and theme classifications remain valid until conformance and
compatibility tests pass.

## UIKit user customization

UIKit supplies customization UI, visibility and ordering persistence via
`customizationIdentifier`, individual stable `UITab.identifier` values,
`allowsHiding`, `isHiddenByDefault`, native placements, and group
`allowsReordering`. Group section IDs can derive from the already-authorized
route addresses. Existing tab identifiers based on native node handles are
session identities. A persistent namespace and authored stable destination
IDs are required before admitting customization. The public options belong
on `NavigationBar.ios` and must keep the declared destination index as
the app callback index. The paired branch Navigator continues to own
routes. Standalone retains its app-owned body.

Before proposing a wire contract, compare native editing in the stock
control and in both existing compositions. Test visibility of a selected tab,
UIKit's automatic selection, application veto and the fixed landing tab,
removal from the strip versus sidebar hiding, native reset, enabled/disabled
items, group leaves, Search, resize, relaunch and authored ID changes.
Determine whether UIKit changes the controller's root array or only its
visible projection. Resolve selections through retained associations if
visible order differs from authored order. Confirm the relevant behavior
on iPadOS 18, 26 and 27, and use the ordinary authored fallback on paths
without a verified native customization surface. The supported iPadOS
deployment floor and the current Natively controller floors are separate.

On the stock iPadOS 27.0 iPad A16 simulator, an actual drag moved Songs
above Albums, and editing hid the selected Saved tab. Completing the
edit left Saved's pane visible. Relaunch opened the authored Home pane,
omitted Saved from the sidebar, and kept Songs above Albums. Native
Reset restored Saved and the original group order. A later user tap on
Saved was vetoed by `shouldSelectTab` and Home remained visible.
The Hide operation and destination activation therefore have different
semantics for this tested configuration.

A proposed public declaration is `NavigationBar.ios.customization`
with a stable, app-scoped identifier and one stable ID per ordinary
destination, in authored order. A fixed, enabled ordinary destination
must remain reachable. Permit per-item native placement, hide
permission and hidden default only for verified roles. Store the
namespace, IDs and native customization defaults for the mounted
controller's lifetime. UIKit owns presentation order, visibility,
its Edit/Reset UI and persistence. Dart owns branch index, route state
and its existing selection commitment. Keep the selected branch when
the user hides its item, with no synthesized navigation callback.
The stock control also accepted direct assignment of an already hidden
destination. It called `didSelectTab` and kept the item hidden. The
existing user activation delegate remains the app intent boundary.
Restoration with a removed ID still needs a stock check. Retain the reference of each
native tab in authored order so edits never change callback indices
or replace a branch's Navigator. Group display order would use existing
section route identity and must preserve router selection veto.

### First UIKit integration approved for implementation

Admit the retained regular iPadOS 27 presentation with explicit
`.tabSidebar` in both bar modes. Compact, older iPadOS and other
platform presentations keep authored ordinary tabs and route fallbacks.
Require a nonempty app-scoped ID, unique nonempty destination IDs,
one enabled fixed ordinary landing destination, and a declaration
whose IDs and native customization defaults remain fixed until the bar
is remounted. The system Search identity stays reserved. Initially
describe `automatic`, `fixed`, `movable` and `optional` placement
with configurable native hide permission and hidden-by-default state.
The fixed landing destination cannot be hidden. Child reorder in the
existing paired sidebar group is optional and uses its authored route
IDs. Section hiding, sidebar-only and pinned roles still need their
own reachability evidence. UI titles and badge values keep their
ordinary live update path.

Use the existing iOS navigation options export at capability 14.
Metadata version 14 adds one `iosCustomization` object containing the
namespace, a tuple per ordinary destination in authored order, and an
optional existing-group reorder flag. Each tuple is the app ID,
placement name, native hide permission and native default-hidden flag.
Validate count, types, role and ID uniqueness, initial fixed landing,
mode and mount invariants before attachment. Apply the namespace,
stable IDs and initial customization defaults before UIKit installs the
tabs. Preserve supported appearance, Search, prominence, primary scroll
and accessory options in their existing owners. Older hosts receive
their existing metadata. A separate viewport or edit event is unnecessary.

Both Natively public bar modes exercised Edit, Hide, Reset, active pane
retention, programmatic selection of the hidden destination and relaunch
restoration on the iPadOS 27.0 simulator. The paired fixture also exercised
application veto. UIKit's modal sidebar owns taps outside the sidebar until
dismissal. Release checks track window resizing, mixed option combinations
and spoken accessibility separately.

## UIKit scoped appearance

A stock iOS 26.4 `viewControllers` control updated retained per-item
badge paint through three colors and restored native red on clearing.
A disposable framework build rendered three foreground and background
pairs in both standalone and paired bars with `UITabBarItem` backing.
That evidence supports considering a badge-specific opt-in. UIKit
does not define the Material error role mapping. Coordinating review
keeps native UIKit badge styling for app error palettes.

For future review, consider a badge-specific `badgeAppearance` field
on `NavigationBar.ios` with optional background and foreground colors.
Apply only explicitly supplied values to retained `UITabBarItem`
backings. Removing the field or clearing a color would restore that
native value without changing the badge string or selection tint.
The supported boundary needs both a negotiated styling field and the
verified backing. The stock per-item and disposable framework tests
establish the iOS 26.4 candidate. The modern `UITab` batch assignment
still held the old color and skipped a requested stage on iOS 27, so
it does not establish a modern styling path.

`UITabBarAppearance` supports surface and shadow appearance as well as
per-state item text, icons and badges. `UITabBarItem` exposes separate
standard and scroll-edge appearance and badge APIs. Modern `UITab` owns
its badge value. Those documented properties establish candidates, with
live rendering, reset, tab strip variants and sidebar behavior to verify.
Test the legacy public tab item path separately from the modern strip,
Search, and docked sidebar. A retained modern comparison already reproduced
stale badge color in stock UIKit, so a new modern probe needs a materially
different documented mapping and live results before admitting tint.
A focused stock legacy probe should establish the viable scope of native
background and separator controls while preserving current default
materials, older hosts and both accessory allocations.

## Approved for implementation — Android indicator and item geometry

Use the existing `NavigationBarThemeData.android` for both ordinary and
paired bars. The same retained Material `BottomNavigationView` and its
existing native intrinsic measurement path own geometry.

| Optional field on `AndroidNavigationBarAppearance` | Dart value | MDC 1.14.0 API |
| --- | --- | --- |
| `indicatorWidth` | Nonnegative finite logical length | `setItemActiveIndicatorWidth` |
| `indicatorHeight` | Nonnegative finite logical length | `setItemActiveIndicatorHeight` |
| `indicatorHorizontalMargin` | Nonnegative finite logical length | `setItemActiveIndicatorMarginHorizontal` |
| `itemPaddingTop` | Nonnegative finite logical length | `setItemPaddingTop` |
| `itemPaddingBottom` | Nonnegative finite logical length | `setItemPaddingBottom` |
| `labelMaxLines` | Positive integer fitting signed 32-bit | `setLabelMaxLines` |

Null restores the corresponding getter value from a stock control with
the same native theme configuration. MDC's label getter takes an
unused integer argument in 1.14.0. The dimensions are rounded once by
the native host using view density. Reject negative, nonfinite and
out-of-range values before mutating views. The proposed converted bound is
Android's measured-size mask (0x00ffffff), which also leaves room for sums
of margins and paddings. Zero is valid for dimensions. A logical width is
the desired width. Material clamps it to the space left by the margins.
Leave width, height and other padding behavior specific to MDC's own
label visibility, indicator and layout rules.

The special MDC match-parent and wrap-content constants are consumed by
`setItemActiveIndicatorExpandedWidth` for icon-start items only. The
ordinary setter treats these negative values as widths and clamps the
icon-top indicator to zero. Pinned Expressive resources request icon-start
at available widths of at least 600dp. The three ordinary indicator fields
apply to the icon-top branch. Expanded indicator metrics and width modes
have a separate native contract and remain under review. The pinned
label implementation removes ellipsis on API levels through 34 when
applying multiple lines. In the tested API 24 Expressive configuration,
the stock labels start at a limit of 999 with no ellipsis. Live
clearing restores that limit and its original rendered geometry. A
separate stock API 24 control initialized at one line starts with END
ellipsis. MDC removes it
when moving to two lines and keeps it absent on returning to one.
The limit and geometry still reset. The behavior through API 34 is
from pinned MDC source. Keep existing native truncation rather than
recreating labels or applying additional text properties.

Advertise Android option capability 3 with the existing symbol. Version 3
extends the version 2 `androidAppearance` object with the six optional fields
above and requires at least one geometry field. Version 2 remains the exact
encoding for prior appearance fields, including on new hosts. For capability
1 or 2, validate the new declaration and omit the new fields, keeping prior
fields where their capability supports them. The detached measurement and
retained display decode through the same configuration. Scope the native
setters to actual changes so selection, badges, press, focus and layout
remain native. Verify applied and cleared pixels and heights with visible
labels, narrow and wide widths, actual text wrapping, tab switching, and
older host/runtime behavior.

## Approved for implementation — explicit UIKit badge appearance

Keep UIKit appearance opt-ins on `NavigationBar.ios`.
`IOSNavigationBarOptions.badgeAppearance` specifies independently
optional foreground and background colors. Apply explicit values only
to the presented `UITabBarItem` backing and restore native paint when
cleared. Each channel retains its captured default independently.
Both fields nil omit the override. A dot has no foreground glyph.
Keep native badge values, interactions and accessibility. The existing
iOS 26.4 proof supports this backing. The prior retained `UITab`
comparison on iOS 27 does not support a modern tint claim. An
independent bar uses its real presented items. A paired bar uses the
ordinary legacy pane items while UIKit owns their tab strip. Neither
style nor clearing changes the selected destination. Ordinary standalone
iPhone controllers can also style the real presented item when it matches
the authored pane, as specified in [ADR-0060](0060-navigation-bar-application-theme.md#ordinary-controller-backed-iphone-strip).
Search, sidebar and the paired modern strip keep native badge paint.

Advertise support via the independent optional
`natively_ios_navigation_bar_badge_appearance_version` symbol at 1.
The existing navigation options tiers retain their runtime and idiom
meanings. The sender uses metadata version 15 only when the badge
field contributes a color. Other policies already admitted by their
existing tiers retain their encodings in the same options object.
On an iOS 18 host with the current underlap tier, v15 plus an accessory
retains that native layout. On the iOS 27 phone, enabling the badge
field does not enable iPad customization. Omission and hosts without
the independent export keep the exact previous options.

## UIKit follow-up under feasibility review

Probe independently optional standard and scroll-edge appearance with
retained copies of the actual bar's UIKit defaults, starting with
background and shadow color. UIKit explicitly ignores scroll-edge
appearance on unmanaged `UITabBar`. A standalone app-owned body may
therefore accept standard paint while retaining native behavior for an
inapplicable scroll-edge option. Do not add a controller or synthesize
edge changes for styling. Check legacy controller-backed and modern
presentations separately, including Search and the sidebar.

### Approved iPad placements and section visibility

Add `pinned` and `sidebarOnly` to `IOSTabCustomizationPlacement`.
Use UIKit's trailing pinned placement and regular sidebar-only placement.
The existing enabled, fixed landing destination remains required.
A pinned destination cannot declare sidebar hiding. A sidebar-only
destination remains an ordinary tab at compact widths. Keep all authored
root IDs in `compactTabIdentifiers`. In the stock iPadOS 27 probe, actual
window resizing from 834 pt to 375 pt made both roles reachable in the
compact strip. A regular-sidebar selection veto retained Home, and
expanding with Vault selected retained the Vault selection.

Add `allowsHiding` and `hiddenByDefault` to
`IOSNavigationSidebarSection`. Section policy requires the existing
paired group and a customization namespace. Keep the first section
visible, and require hide permission for a hidden default. Apply
`allowsHiding`, `isHiddenByDefault` and any initial `isHidden` before
assigning the tab array so UIKit can restore persisted choices. Keep
authored route addresses, order and visibility defaults stable while
mounted. Group landing and the body's ordinary links remain reachable
at compact widths. Stock Edit, Done and Reset kept a hidden selected
section selected, persisted its hidden state across relaunch and
restored the visible default. A programmatic selection targeted a
hidden section without invoking the user intent delegate.

Tier 16 applies only to the iPadOS 27 tab/sidebar
mapping already admitted at tier 14. A packet uses version 16 only
when it carries a new placement or nondefault section visibility
policy. The `iosCustomization.destinations` tuple keeps its shape and
admits the two new placement names. An optional
`iosCustomization.sectionVisibility` lists one
`[allowsHiding, hiddenByDefault]` Boolean tuple per existing grouped
section in authored order. Reject it outside a paired group, on
other runtimes, or when its count or policies are invalid. Version
16 can also carry the independently negotiated badge object. Existing
v14 and v15 packets keep their shapes. A tier 14 host encodes new
placements as `automatic` and omits section visibility. Earlier
fallbacks keep ordinary destinations and app links.

UIKit owns placement, Edit, Reset and persistence. Dart owns accepted
selection, veto and the branch's existing navigation and Back. Public
fixture verification must cover both bar modes, selected hidden sections
and Back, resize and restoration, and existing Search and accessory
options. Implementation and verification are under coordinating review.

## Evidence required for admission

Exercise public declarations in standalone and paired fixtures. Compare
stock controls and check live change and clearing, interaction, selection,
pressed and focus behavior, restoration and native accessibility. Android
coverage includes the deployment floor, API 28 for outline shadows, and
the current Expressive host on phone and wide layout. UIKit coverage
includes legacy and modern phones, regular and compact iPad layouts,
keyboard and spoken accessibility, native reset, and accessory/Search
regressions. Keep photos and logs as compact evidence outside the repo.

[Pinned MDC NavigationBarView](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/navigation/NavigationBarView.java)
· [Android navigation bar design](https://m3.material.io/components/navigation-bar/overview)
· [Apple iPad customization](https://developer.apple.com/documentation/uikit/elevating-your-ipad-app-with-a-tab-bar-and-sidebar)
· [UIKit tab bar appearance](https://developer.apple.com/documentation/uikit/uitabbarappearance)

## Approved iOS standard and scroll-edge paint

Add optional `standardAppearance` and `scrollEdgeAppearance` to
`IOSNavigationBarOptions`. Each accepts a const `IOSNavigationBarAppearance`
with optional `backgroundColor` and `separatorColor`. An empty value has the
same meaning as omission. These are explicit per-bar colors. UIKit still owns
item appearance, native materials, selection, and the transition between
standard and scroll-edge presentations.

On iOS 18, a visible independent bottom `UITabBar` admits standard appearance.
A visible bottom bar contained by the paired `UITabBarController` also admits
scroll-edge appearance when UIKit can observe the scroll edge in its existing
pane. A top strip, sidebar, unmanaged scroll-edge declaration, iOS 15–17,
iOS 26 and later, Android and older hosts retain existing paint. Physics,
scroll association, placement and native customization keep their own
contracts. The physical XS proof verifies iOS 18.7.12 phone behavior.
The regular iPad top and sidebar path has its existing native default
contract. No iPad device result is inferred from the XS.

Copy each actual native bar's baseline appearance before overriding it.
Restore the exact baseline, including a nil scroll-edge appearance. When
UIKit's baseline edge is nil and only part of it is supplied, resolve its
documented transparent form based on the effective standard appearance.
Verify the separator-only case against actual stock clear pixels and
preserve the native behavior of every omitted slot. The bar's own
appearance state belongs to the retained view and clears when the bar
becomes ineligible. UIKit chooses the active edge and animation.

An independent optional capability, version 1, authorizes the new metadata
version 17 only when an applicable appearance declaration is present.
The existing iOS 18 option tier remains 13, including on a badge-bearing
association. Omission and a missing or unknown independent capability
retain existing bytes. See the FFI reference for strict packet validation.

## Approved Android expanded indicator geometry

Extend the existing `AndroidNavigationBarAppearance` with
`expandedIndicatorWidth`, `expandedIndicatorHeight` and
`expandedIndicatorHorizontalMargin`. The width is a const
`AndroidNavigationBarExpandedIndicatorWidth` with constructors
`.fixed(double)`, `.matchAvailable()` and `.wrapContent()`. Null restores
the native value. Height is a minimum logical length, and the horizontal
margin is a logical length on either side. All lengths are finite and
nonnegative and use the existing native pixel conversion and bounds.

MDC applies expanded geometry only to its icon-start items. It calculates
match from available width minus both margins. Fixed width is bounded by
that space. Wrap uses the measured content. Item height may exceed the
requested minimum when its content requires it. Native label-visibility
or indicator-resize rules can further influence the final shape. The
three modes set their actual MDC values. Verify live mutation and reset
against stock retained items, since equivalent painted widths can occur
during a mode switch even when the native width getters differ.

Android options capability 4 admits only the three additional expanded
values in the existing nested appearance object. Earlier hosts receive
the projections they already support. Icon-top appearance and selection
continue through their current MDC owners.

## Material indicator visibility, font scale and label spacing

Coordinating review approves a scoped capability 5 amendment.
`AndroidNavigationBarAppearance` adds four optional values:
`activeIndicatorEnabled`, `labelFontScalingEnabled`,
`activeIndicatorLabelPadding` and `iconLabelHorizontalSpacing`.
The first two map independently to Material's active indicator and label
font scaling controls. The lengths are finite nonnegative logical Android
dimensions. The indicator label padding uses Material's indicator-to-label
spacing. Horizontal icon-label spacing applies in Material's icon-start
layout. Native label visibility rules, icon gravity, selection and item
identity continue to determine where and how the bar presents its labels.

Both compositions use the existing native appearance owner and its fresh
themed `BottomNavigationView` as the source of reset values. Each value
clears independently through a matching public MDC getter and setter. Omitted
fields preserve the native defaults. Older hosts project the supported
earlier appearance keys, and other platforms ignore this Android appearance.
Expanded indicator insets remain pending because the pinned native bar's
lateral reset falls back to a non-public dimension with no public getter.

The existing versioned JSON `androidAppearance` object carries these values.
Version 5 requires at least one of the four new keys and accepts valid earlier
fields. It preserves the existing wire format and version for earlier
appearance without the new values. See the FFI reference for validation.

# Pinned AppBar API-fidelity audit

Status: repeated for the owner-approved implementation on 3 November 2026.
The complete inventory below was rechecked against pinned Flutter source; the
isolated oracle was rerun successfully (54 resolution and 12 placement cases).
`centerTitle` is experimentally admitted with the approved native deviations.
See [implementation validation](implementation.md) for the separate native checks.

Flutter API verified: complete `material.AppBar` constructor (34 entries),
corresponding stored public properties, `preferredSize`, `preferredHeightFor`,
`StatefulWidget`/`PreferredSizeWidget` shape, effective center resolution and
`NavigationToolbar` whole-middle placement.

Flutter baseline: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
Existing pinned SDK checkout used for execution:
`/Users/binemmanuel/Projects/flutter-3.47.2-oracle`. No SDK/worktree was created.

Primary pinned sources:
[AppBar](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart#L195),
[center resolution](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart#L805),
[NavigationToolbar](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/navigation_toolbar.dart#L99),
[separate FlexibleSpaceBar title preference](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/flexible_space_bar.dart#L104).

## Verified centerTitle behavior

* Signature: nullable named `bool? centerTitle`, implicit null default, readable
  `final bool? centerTitle`. No `titleAlignment` argument exists on Flutter AppBar.
* Resolution: explicit value → `AppBarThemeData.centerTitle` → platform default.
  Android/Fuchsia/Linux/Windows default false. iOS/macOS default true for null or
  fewer than two actions, false for two or more. The oracle exercises both target
  platforms, 0/1/2 actions, both theme values/null and both explicit values/null.
* Explicit true/false override the theme and platform/action-count heuristic.
* True positions the entire middle widget toward the whole NavigationToolbar
  midpoint, then shifts it if necessary to fit leading/trailing allocation and
  spacing. False places the middle at logical start after leading and spacing.
  RTL mirrors the placement. This is not a Text paragraph-alignment parameter.
* The title is an arbitrary Widget. AppBar constrains it through its title box;
  it has no subtitle or expanded-title parameter. Flutter's separate
  FlexibleSpaceBar owns its own title centering. That source is context, not a
  proposed Natively FlexibleSpaceBar admission or SliverAppBar-conformance claim.

Two oracle tests pass: 54 resolution cases and 12 hand-calculated whole-middle
placements. The oracle's first run read an in-progress AnimatedTheme during a
theme replacement; the final reference waits for settlement. The initial failed
log is retained and is not attributed to a Flutter or Natively defect. See
[evidence](evidence/README.md).

## Complete pinned constructor/property inventory

A = admitted now within existing scope. E = experimental within the stated
native contract (including restricted ADR-0045 composition). D = deferred to the named subsystem. N = not admitted with
the reason stated. Each row covers both
constructor entry and corresponding readable property. Nothing absent from
Natively is classified merely because it is absent.

The authoritative existing `docs/API_FIDELITY.md` AppBar table is used together
with accepted ADR amendments. The Nov 3 avatar audit describes some unchanged
N entries as D (for example leadingWidth and header semantics). This assessment
does not silently broaden their admission: it retains the normative restrictions
below and leaves that unrelated documentation reconciliation to its owner.

| # | Pinned entry (default where non-null) | Classification and exact scope |
| --- | --- | --- |
| 1 | key | A: existing Element/native semantic identity |
| 2 | leading | A: admitted native buttons; E: approved passive/composed hosted leading. No new leading allocation |
| 3 | automaticallyImplyLeading (`true`) | A: native back/up inference; drawer/fullscreen-close inference D to scaffold/route scopes |
| 4 | title | A: plain projected Text/component, native font/color/direction subset; E: standard compact passive composition. Existing large plain-title mapping unchanged |
| 5 | actions | A: admitted button projection; E: existing composed action content/native primary overflow. Ongoing application-menu work is not admitted by this task |
| 6 | automaticallyImplyActions (`true`) | N: end-drawer inference has no currently admitted native drawer mapping |
| 7 | flexibleSpace | D: native flexible/expanded composition subsystem; arbitrary background composition N without an approved host |
| 8 | bottom | D: tabs/accessory scope and native iOS mapping verification |
| 9 | elevation | D: native bar appearance; exact Material shadow/elevation presentation N |
| 10 | scrolledUnderElevation | D: native scroll-linked bar appearance; exact Material presentation N |
| 11 | notificationPredicate (`defaultScrollNotificationPredicate`) | D: native scroll/header appearance event integration |
| 12 | shadowColor | D: native bar appearance |
| 13 | surfaceTintColor | N: no approved shared Material surface-tint mapping |
| 14 | shape | N: arbitrary ShapeBorder needs custom bar rendering/clipping |
| 15 | backgroundColor | D: shared native bar appearance |
| 16 | foregroundColor | D: native bar appearance/inheritance |
| 17 | iconTheme | D: native bar icon inheritance |
| 18 | actionsIconTheme | D: native action icon inheritance |
| 19 | primary (`true`) | N: a second inner safe-area owner conflicts with Scaffold/native controller ownership |
| 20 | centerTitle | E: same nullable signature/default, native compact mapping on Android plus documented and tested iOS no-op; Android-specific compact override wins. No theme/action-count resolution or shared expanded alignment |
| 21 | excludeHeaderSemantics (`false`) | N: no approved override of native bar accessibility ownership |
| 22 | titleSpacing | D: Android native margin/placement scope; forced equivalent UIKit placement N |
| 23 | toolbarOpacity (`1.0`) | N: Flutter toolbar fading has no approved owner beside native transitions |
| 24 | bottomOpacity (`1.0`) | N: no approved bottom/fading mapping |
| 25 | toolbarHeight | A: existing Android standard explicit/native-intrinsic contract; non-null rejected on UIKit and medium/large. No change |
| 26 | leadingWidth | N: non-null currently rejected; no approved public leading-size override |
| 27 | toolbarTextStyle | D: native bar typography/inheritance |
| 28 | titleTextStyle | D: native title typography; existing child Text style subset unchanged |
| 29 | systemOverlayStyle | D: window/system UI owner's shared style API |
| 30 | forceMaterialTransparency (`false`) | N: no approved Material-specific transparency equivalent |
| 31 | useDefaultSemanticsOrder (`true`) | N: no approved replacement of native accessibility ordering |
| 32 | clipBehavior | N: Flutter Material-internal clipping switch; native hosted allocation clipping is separate |
| 33 | actionsPadding | D: Android native action margin/placement scope; forced equivalent UIKit placement N |
| 34 | animateColor (`false`) | N: native bar owns color transitions; no approved Flutter animation execution mapping |

Relevant additional public members: `preferredSize`, static `preferredHeightFor`,
and PreferredSizeWidget type compatibility remain **D** to preferred-size
compatibility. Flutter `AppBar.createState`/StatefulWidget subtype compatibility
is **N**: Natively AppBar is native-control configuration. Ordinary inherited
Widget/key/Element behavior uses Natively's existing contracts. No new Flutter
State type, diagnostics surface or framework inheritance is promised.

Natively-only current parameters `subtitle`, `search`, `ios`, `android` and
`titleSize` retain their accepted scope and validation. AndroidAppBarStyle's
complete current three-entry constructor/properties (`collapsingSize`,
`titleAlignment`, `expandedTitleAlignment`), value equality/hash and two-value
alignment enum are unchanged. Shared centerTitle is a fallback for only the
compact field. Existing IOSAppBarStyle action grouping/large-title configuration
is unchanged; this task invents no iOS alignment convenience property.

## Intentional native deviations approved for this property

1. Null preserves the native representation's default; no Flutter AppBarTheme or
   action-count heuristic. Native title defaults may change with native style.
2. Android plain labels use MDC's native centering/narrowing, not Flutter's exact
   middle-widget shift/spacing. Configured leading can reduce the Toolbar region.
   A composed title uses the existing native custom-child gravity and finite
   allocation, not MaterialToolbar's plain-label algorithm.
3. Compact native subtitle placement follows the preference; Flutter AppBar has
   no subtitle parameter. Expanded title/subtitle placement remains independent.
4. Both iOS boolean values preserve native placement. Explicit false may remain
   centered in compact presentation; true does not center a large title. This
   compatibility behavior must be documented/tested, not called visual parity.
5. Existing composed title restrictions, native truncation, search crowding and
   native transitions remain. No guaranteed title visibility or cross-platform
   pixel identity is promised.

The owner explicitly approved these four scoped decisions and the corresponding
[ADR-0042 amendment](../../adr/0042-native-appbar-large-titles.md#accepted-amendment--shared-compact-centertitle-2026-11-03).
This audit records that approval; it does not grant it. Existing unrelated AppBar
deviations and admission limits are unchanged. No phase completion is asserted.

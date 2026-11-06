> Historical pre-MenuAnchor API audit. The button nativeMenu contract was rejected and removed under owner-approved D1–D4. This file preserves the prior audit/provenance; current executable examples and complete classifications are in proposed-api.md and api-compatibility-review-2026-11-04/menu-anchor-surface.md. Old examples below are not current API.

# AppBar application menus: pre-implementation API audit

Status: **repeated against the implemented experimental slice, 2026-11-04**.
Owner approval is recorded in ADR-0047. P below identifies this slice's new
experimental configuration, now implemented; it does not admit the larger
Flutter menu facades. Runtime acceptance limits are in the implementation report.

Flutter API verified: pinned source constructors and corresponding public stored
properties for AppBar, all four IconButton constructors, TextButton/default/icon,
PopupMenuButton, PopupMenuItem, CheckedPopupMenuItem, MenuAnchor, MenuItemButton;
relevant PopupMenuEntry, PopupMenuButtonState, MenuController and showMenu members.
ButtonStyle/styleFrom classifications are retained as exhaustively listed below.

Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Read with `git show` from
`/Users/binemmanuel/development/flutter`; installed checkout was not switched.
Installed HEAD is `5fc346839b5d0eef006ed8404392afb4dfae428d` and is not the oracle.

Pinned sources: [popup_menu.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/popup_menu.dart),
[menu_anchor.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/menu_anchor.dart),
[raw_menu_anchor.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/raw_menu_anchor.dart),
[icon_button.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/icon_button.dart),
[text_button.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/text_button.dart),
[app_bar.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart).

Classification: A = admitted now within existing restrictions; D = deferred to
the named subsystem with a concrete native path; N = not admitted because no
approved equivalent ownership/mapping exists. P = proposed for this slice, then
experimental only after tests. An equivalent small native concept does not admit
an entire Flutter class. Missing parameters are never classified solely by absence.

## AppBar — complete constructor and relevant properties

No new AppBar field. All 34 entries rechecked; existing classifications unchanged.

| Entries | Classification |
| --- | --- |
| key, leading, title, actions, automaticallyImplyLeading | A within current native/ADR-0045 contracts; P menu buttons in existing leading/actions. No drawer inference. |
| toolbarHeight | A existing Android standard explicit/intrinsic contract; not UIKit managed chrome or medium/large. Menu contents do not measure the trigger. |
| automaticallyImplyActions | D drawer/end-drawer inference. |
| flexibleSpace | D native flexible/expanded composition. |
| bottom | D native accessory slot / PreferredSizeWidget admission. |
| elevation, scrolledUnderElevation, shadowColor | D native bar appearance/scroll-linked profile; exact Material shadow/elevation N. |
| notificationPredicate | D native scroll/header event integration. |
| backgroundColor, foregroundColor, iconTheme, actionsIconTheme | D shared native bar appearance/inheritance. |
| centerTitle, titleSpacing, leadingWidth, actionsPadding | D native placement/margin/explicit leading sizing; leadingWidth still rejects non-null. |
| excludeHeaderSemantics, useDefaultSemanticsOrder | D native header/order compatibility; existing native accessibility remains. |
| toolbarTextStyle, titleTextStyle | D native toolbar typography. |
| systemOverlayStyle | D public window/environment style integration. |
| surfaceTintColor, shape, primary, toolbarOpacity, bottomOpacity, forceMaterialTransparency, clipBehavior, animateColor | N as Flutter Material painting/safe-area/fading switches; no approved native equivalent. Native safe area/clipping remain owned separately. |

`preferredSize`, `preferredHeightFor`, PreferredSizeWidget/StatefulWidget subtype
compatibility: D preferred-size/API subsystem. No Flutter public State facade.
Natively extensions subtitle/search/ios/android/titleSize unchanged. Complete
per-entry detail remains in the [repeated composition audit](../../reports/appbar-avatar-api-audit-2026-11-03.md).

## IconButton — complete surface of all four constructors

The same 26 pinned entries apply separately to default/filled/filledTonal/outlined.

| Entry | Classification and proposed effect |
| --- | --- |
| key | A; retain Element/native control/content identity in menu mode. |
| iconSize | A glyph path; composed-content restrictions unchanged; no menu-row sizing. |
| visualDensity, padding, alignment, constraints | A existing native whole-trigger size/insets/alignment restrictions. |
| color, disabledColor | A projected glyphs; explicit arbitrary composed foreground remains N/rejected. No menu inheritance. |
| focusColor, hoverColor, highlightColor | A current native effect/background path only. |
| splashRadius, splashColor | N Flutter ink rendering. |
| required nullable onPressed | A ordinary behavior. P menu mode requires null and effective enabled derives from NativeMenu. No new callback overload. |
| onHover | A native visible-control observation, not popup-row hover. |
| onLongPress | A current eligible glyph path; N composed path. P reject while nativeMenu is supplied to avoid competing menu ownership. |
| mouseCursor | N on existing IconButton surface; dedicated native pointer mapping unapproved. |
| focusNode, autofocus | A existing native visible-control focus path; no control focus promise while overflowed. |
| tooltip | A; P require nonempty trigger/overflow/accessibility name for every menu IconButton. |
| enableFeedback | A existing native sound/haptic flags, not custom motion or AX suppression. |
| style | A current supported subset below; styles trigger only. |
| statesController | A native-state observation; P menu effective enabled participates; do not replay transient state. |
| isSelected, selectedIcon | A independent trigger selection/passive-content replacement; no automatic menu check selection. |
| required icon | A glyph or experimental hosted passive subtree (ADR-0045). P same subtree with native menu primary action. |

All matching public fields retain the same classification. Natively `ios` extension
unchanged. Proposed `nativeMenu` is additional and deliberately not Flutter-looking.

All 26 `IconButton.styleFrom` entries:

| Entries | Classification |
| --- | --- |
| foregroundColor, disabledForegroundColor | A projected native foreground; N for unsupported arbitrary composed foreground. |
| backgroundColor, disabledBackgroundColor, focusColor, hoverColor, highlightColor, overlayColor | A current native background/effect mapping. |
| minimumSize, fixedSize, maximumSize, iconSize, side, shape, padding, visualDensity, tapTargetSize, enableFeedback, alignment | A subject to existing native platform/profile/bounds restrictions; no row styling. |
| shadowColor, surfaceTintColor, elevation, enabledMouseCursor, disabledMouseCursor, animationDuration, splashFactory | N current unsupported shadow/ink/cursor/animation paths. |

## TextButton and Natively Button — complete touched surfaces

TextButton default's 12 entries: key/onPressed/onLongPress/onHover/onFocusChange/
style/focusNode/autofocus/clipBehavior/statesController/isSemanticButton/child are A
within existing projection/native-control restrictions. P only: onPressed must be
null and onLongPress absent in menu mode; native enabled semantics change as
described above. Normal callbacks and native label/semantic role remain.

TextButton.icon's 13 entries: key/onPressed/onLongPress/onHover/onFocusChange/style/
focusNode/autofocus/clipBehavior/statesController/icon/label/iconAlignment are A
within existing native text/image projection. The same P restriction applies.
It has **no upstream isSemanticButton argument**. Child/label stays single-line
projected Text through admitted wrappers, not arbitrary composed content.

Relevant inherited properties: enabled A (ordinary nullable callback OR semantics;
P explicit menu mode); tooltip D tooltip subsystem; deprecated base iconAlignment
N ignored Flutter base-field facade. createState/defaultStyleOf/themeStyleOf/
allOrNull/defaultColor/scaledPadding and ButtonStyleButton subtype N as Flutter
rendering/State implementation APIs. Existing Element/theme owners remain.

All 25 ButtonStyle fields and 29 TextButton.styleFrom entries:

| Surface | Classification |
| --- | --- |
| textStyle, foregroundColor, backgroundColor, overlayColor, padding, minimumSize, fixedSize, maximumSize, alignment, iconColor, iconSize, iconAlignment, side, shape, visualDensity, tapTargetSize, enableFeedback | A existing native restrictions; shape iOS only, not arbitrary/custom paths. |
| mouseCursor, elevation | D native pointer cursor and future native ElevatedButton profile respectively. |
| shadowColor, surfaceTintColor, animationDuration, splashFactory, backgroundBuilder, foregroundBuilder | N Flutter shadows/layers/ink/caller-owned native feedback timing. |
| styleFrom additional disabledForegroundColor, disabledBackgroundColor, disabledIconColor | A corresponding native state properties. |
| styleFrom enabledMouseCursor, disabledMouseCursor | D native pointer mapping; replaces the field's one mouseCursor entry. All other styleFrom names classified by corresponding field above. |

ButtonStyle copyWith/merge/equality/hash A for admitted fields; lerp/diagnostics D
animation/value/diagnostic subsystem. The [existing exact audit](../../API_FIDELITY.md#approved-expansion-verification-boundary)
and ADR-0037 H4 remain authoritative, including state null fallback and explicit
child precedence. No new menu-row ButtonStyle interpretation.

Generic Button is Natively-specific: complete existing key/label/nullable required
onPressed/ios, properties and createElement path unchanged except P nativeMenu and
its effective enabled rule. No FilledButton/ElevatedButton/OutlinedButton class is
introduced; these are not existing implemented families here.

## Flutter menu alternatives — exhaustive constructor/property classification

None of these classes is introduced. D entries below identify a future native
menu API subsystem; they do not reserve these Flutter names or claim parity.

### PopupMenuButton

| Every constructor entry / matching field | Decision |
| --- | --- |
| key | D native menu-trigger widget facade using existing keyed control owner; no new wrapper now. |
| itemBuilder, initialValue, onSelected, enabled | D native menu facade with native data projection; P equivalents are immutable items/per-item callback/checked/explicit enabled, not these signatures. |
| onOpened, onCanceled | D native presentation lifecycle observation; separate dismissal API/evidence required. |
| tooltip, padding, child, icon, iconSize, iconColor, enableFeedback, style | D facade over current native trigger projection, preserving existing restrictions. |
| elevation, shadowColor, surfaceTintColor, menuPadding, borderRadius, splashRadius, offset, shape, color, constraints, position, clipBehavior, useRootNavigator, popUpAnimationStyle, routeSettings, requestFocus | N exact Flutter menu painting/route/overlay/focus-placement contract. Some individual native styles may have future mappings, but this slice does not infer them. |

`PopupMenuButtonState.showButtonMenu`, State subtype and createState: N Flutter
popup-route/State facade; native controller subsystem would need its own spec.
No public isMenuExpanded getter exists in this pinned class; `_isMenuExpanded`
is private. `PopupMenuPosition.over/under` exact geometry N.

### PopupMenuItem and CheckedPopupMenuItem

PopupMenuItem complete entries: key/value/onTap/enabled/height/padding/textStyle/
labelTextStyle/mouseCursor/child. D key/value/onTap/enabled to future native row
facade; P data counterparts only. D textStyle/labelTextStyle to native menu
typography/state-style mapping. D mouseCursor to native pointer subsystem.
N exact Flutter height/padding and arbitrary child rendering/measurement.

CheckedPopupMenuItem complete entries: key/value/checked/enabled/padding/height/
labelTextStyle/mouseCursor/child/onTap. Same classifications; checked D future
native row facade, P application-controlled native check state. No Flutter
checkmark fade or implied automatic toggle. Inherited textStyle keeps its
PopupMenuItem classification. Matching stored/inherited fields same decisions.

PopupMenuEntry key/height/represents and PopupMenuItemState buildChild/handleTap/
State/createState: N Flutter Element/route/row lifecycle facade; native rows are
not widget Elements. Dividers/grouping not added: D native grouping subsystem
where native APIs exist, rather than arbitrary painted children.

### MenuAnchor

| Every constructor entry / matching field | Decision |
| --- | --- |
| key, controller, childFocusNode, onOpen, onClose | D future native menu hosting/controller/lifecycle subsystem; native focus remains native. |
| style | D audited native style subset; exact Flutter MenuStyle parity N. |
| menuChildren, builder, child | N arbitrary menu widget trees / builder-owned overlay interaction; trigger uses existing supported button. |
| alignmentOffset, reservedPadding, layerLink, clipBehavior, anchorTapClosesMenu (deprecated), consumeOutsideTap, crossAxisUnconstrained, useRootOverlay, animated, onAnimationStatusChanged | N Flutter overlay placement/layout/gesture/motion ownership. Native defaults own these concerns. |

StatefulWidget/createState facade N. MenuController implicit constructor, isOpen,
open(position:), close, closeChildren, maybeOf(context), maybeIsOpenOf(context):
D dedicated native controller/hosting observation subsystem; exact arbitrary
coordinate/submenu/Flutter ancestor lookup behavior N. No controller in this slice.

### MenuItemButton

| Every constructor entry / matching field | Decision |
| --- | --- |
| key, onPressed, semanticsLabel, leadingIcon | D future native row facade; P equivalents label/callback/native icon data only. |
| onHover, requestFocusOnHover, onFocusChange, focusNode, autofocus, shortcut, statesController | D dedicated native menu event/focus/shortcut observation mapping. No Dart row focus machinery. |
| style | D audited native row style subset; exact Flutter ButtonStyle row rendering N. |
| clipBehavior, trailingIcon, closeOnActivate, overflowAxis, child | N arbitrary Flutter row rendering/layout/dismissal ownership in this slice. Native submenu/check affordances are not arbitrary trailing widgets. |

`enabled` derived getter D future facade (P enabled + callback presence); State/
createState facade N. This is a check-marked native command menu, not the complete
Flutter CheckboxMenuButton/RadioMenuButton or Material persistent multi-select API.

### showMenu

All 18 arguments: context/position/positionBuilder/items/initialValue/elevation/
shadowColor/surfaceTintColor/semanticLabel/shape/menuPadding/color/useRootNavigator/
constraints/clipBehavior/routeSettings/popUpAnimationStyle/requestFocus are N for
this function's Flutter Navigator/PopupRoute/RenderBox positioning contract.
Future native controller APIs are D separately. No Future result/route facade.

## New configuration and resource admission

Every proposed NativeMenu entry: items/enabled/iosPreferredElementSize is P, with
the exact native mapping in ADR-0047. Every NativeMenuItem entry:
id/label/materialIcon/sfSymbol/iconColor/enabled/checked/onSelected is P. The
three IOSNativeMenuElementSize values small/medium/large are P; Android intentional
no-op. These classes are configuration, not widgets and have no build/State facade.

No Icon constructor/property is modified. Menu resources use existing IconData
codePoint/fontFamily/fontPackage/matchTextDirection and SFSymbol identities/
availability/directional resolution; no new resource class or icon catalogue.
IconData.fontFamilyFallback remains D native fallback verification. Equality/hash
remain existing behavior. No ignored Icon widget size/color/style parameters.

Intentional deviations: native AppBar/control geometry and automatic overflow;
menu as explicit existing-button primary action with onPressed null; app-controlled
check state; native close-on-selection; snapshot refresh only on reopening;
native fonts/metrics/placement/motion/focus/accessibility; no arbitrary row widgets,
Flutter popup route or exact platform visual parity. Android uses the available
official Compose Material3 1.5.0-beta02 Expressive menus for visible buttons. Automatic overflow remains AppCompat and can differ visually. Deferred and not-admitted are distinct.

This full source audit was repeated against the implementation; baseline entries retain their explicit classifications. New
native/oracle tests must establish the claimed semantics independently; this
source audit alone establishes no runtime, appearance, input or AX acceptance.

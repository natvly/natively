# Pinned Flutter menu compatibility audit — correction review

**Review only; no new Flutter facade is admitted by this document.** 2026-11-04.

Continuation/erratum: the earlier NativeMenuButton recommendation below is not
approved and is superseded as a recommendation by the
[MenuAnchor assessment](menu-anchor-assessment.md). The
[decision-specific delta](menu-anchor-surface.md) classifies the concrete bounded
proposal without changing the baseline. It also corrects an omitted public member:
CheckboxMenuButton.enabled is onChanged!=null at pinned menu_anchor.dart:1479.
CheckboxMenuButton is a StatelessWidget with build, not a StatefulWidget with
createState. Its existing parameter inventory below is unchanged.

Flutter API verified: IconButton default/filled/filledTonal/outlined and styleFrom;
MenuAnchor, MenuController, MenuItemButton and styleFrom, CheckboxMenuButton,
PopupMenuButton and relevant public State members. Every constructor parameter
and corresponding stored property is classified below. This includes candidate
APIs not recommended for admission, so the user's examples can be evaluated
without treating their syntax as authorization.

Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Source was read with git show from `/Users/binemmanuel/development/flutter`, not
from its different installed HEAD. No SDK checkout/branch change.

Primary pinned sources:
- [IconButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/icon_button.dart)
- [MenuAnchor, MenuItemButton, CheckboxMenuButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/menu_anchor.dart)
- [MenuController](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/raw_menu_anchor.dart)
- [PopupMenuButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/popup_menu.dart)

Classification:
- **A** = admitted now within existing approved restrictions, not new acceptance.
- **D** = deferred to the named later native subsystem; a concrete candidate
  native path is identified. This is not implemented support.
- **N** = not admitted; no approved mapping for the stated full semantics, or a
  concrete supported-platform path remains unestablished. This does not assert
  that a native alternative is impossible.

The recommended NativeMenuButton is a separate Natively extension. Its complete
11-parameter proposal is audited in proposed-adr-amendment.md; it is **pending
approval**, not A. Likewise the retained NativeMenu model does not admit a Flutter
class merely because it shares some concepts.

## IconButton — 26 parameters on EACH of all four constructors

Pinned constructors: icon_button.dart:186–214,220–248,256–284,291–319. Matching
public fields have the same classifications. Inherited key identity is included.

| Parameter(s) | Classification / exact boundary |
| --- | --- |
| key | A existing keyed identity, with type compatibility still required. |
| iconSize | A projected glyph path; composed-content size restrictions unchanged. |
| visualDensity, padding, alignment, constraints | A existing whole-control/native bounds and insets restrictions. |
| splashRadius, splashColor | N Flutter ink presentation; do not paint it in Dart. |
| color, disabledColor | A existing projected glyph mapping; not arbitrary composed foreground recoloring. |
| focusColor, hoverColor, highlightColor | A existing native effect/background subset. |
| onPressed | A required nullable callback with null-disabled semantics. **Current menu override is a confirmed incompatibility, not A and not an acceptable silent deviation.** |
| onHover | A existing native trigger observation. |
| onLongPress | A existing eligible glyph path, subject to onPressed being nonnull for IconButton; composed-content restriction unchanged. Do not enable IconButton using this callback alone. |
| mouseCursor | N existing IconButton surface; dedicated native pointer mapping not approved. |
| focusNode, autofocus | A existing visible-control native focus mapping; no forced overflow focus promise. |
| tooltip | A existing semantic/tooltip mapping; new distinct menu trigger requires a nonempty name. |
| enableFeedback | A existing native sound/haptic flags, not visual/motion ownership. |
| style | A existing audited trigger-only subset. |
| isSelected, selectedIcon | A existing trigger selection/content replacement; separate from menu row checked state. |
| statesController | A existing native-state observation; must report ordinary null-disabled state correctly. |
| icon | A required Widget with existing glyph or passive composed-content restrictions. |

This accounts for 26 entries per constructor. Natively `ios` remains an existing
extension. The proposed correction removes the new `nativeMenu` extension from
these constructors. Readable extension getters enabled/onFocusChange/clipBehavior/
isSemanticButton do not create additional Flutter IconButton parameters.

Pinned semantics: docs at 438–439, onPressed field 497; Material3 build 754–764
passes null onPressed and suppresses long press; Material2 at 811–814 gates focus,
tap and long press on onPressed, with enabled semantics at 838. No Flutter
nativeMenu parameter or menu exception exists. The correction must test these
observable requirements independently; source inspection is not a runtime oracle.

IconButton.styleFrom — all 26 named parameters:

| Parameters | Classification |
| --- | --- |
| foregroundColor, disabledForegroundColor | A existing projected native foreground restrictions. |
| backgroundColor, disabledBackgroundColor, focusColor, hoverColor, highlightColor, overlayColor | A current native background/effect mapping. |
| minimumSize, fixedSize, maximumSize, iconSize, side, shape, padding, visualDensity, tapTargetSize, enableFeedback, alignment | A existing profile/platform/bounds restrictions; shape is not arbitrary custom drawing. |
| shadowColor, surfaceTintColor, elevation, enabledMouseCursor, disabledMouseCursor, animationDuration, splashFactory | N existing unapproved shadow/ink/cursor/animation paths. |

Public build/debugFillProperties and StatelessWidget type relationship: existing
Natively element implementation, no Flutter rendering/diagnostic subtype parity
admitted (N for those facades). This does not change callback compatibility.

## MenuAnchor — 19 parameters, matching properties and public members

Pinned constructor: menu_anchor.dart:244–268. These signatures in the user's
example are correct: required `List<Widget> menuChildren`, and
`MenuAnchorChildBuilder` = Widget Function(BuildContext, MenuController, Widget?).
No extra onPressed or enabled parameter exists on MenuAnchor.

| Parameter(s) | Classification / mapping assessment |
| --- | --- |
| key | D later Phase 15 native menu-facade admission using existing keyed association/identity. |
| controller | N pending a uniform public programmatic/observation mapping for both retained UIKit trigger paths and the supported OS floor. Not a no-op or fake boolean. |
| childFocusNode | D later native menu focus-association slice: existing FocusNode plus actual native trigger focus return; keyboard traversal contracts require dedicated validation. |
| style | N full MenuStyle stateful geometry/appearance is not the existing native default/limited styling contract. Individual public-native style subsets need their own complete audit before admission. |
| alignmentOffset, reservedPadding, layerLink | N exact coordinate/layer/edge-padding ownership not established across native components. Native placement is not implemented by accepting and ignoring these values. |
| clipBehavior | N Flutter menu clipping policy; native popup owns clipping. |
| anchorTapClosesMenu | N deprecated Flutter tap-region behavior; no approved equivalent native cross-platform policy switch. |
| consumeOutsideTap | N Flutter gesture-arena/outside-tap propagation policy, not a generic native dismissal toggle. |
| onOpen, onClose | N pending complete native presentation lifecycle mapping; UIButton hooks alone do not establish the UIBarButtonItem path or exact timing. |
| crossAxisUnconstrained, useRootOverlay | N Flutter overlay/layout ownership with no approved native equivalent contract. |
| animated, onAnimationStatusChanged | N Flutter animation option/status semantics, including default animated=false. Native motion remains platform-owned; silently animating while accepting false is not exact compatibility. |
| menuChildren | D later restricted native row facade: project approved labeled/check commands through existing descriptor, not arbitrary Flutter-rendered rows. Nested/full arbitrary widget content remains N. |
| builder, child | D later native trigger-composition facade: existing retained button/passive subtree association is a path. Builder invocation on actual open/close additionally depends on the currently N lifecycle/controller decision. Do not admit only initial build and claim the full builder contract. |

Public members: createState, debugDescribeChildren, debugFillProperties — N Flutter
State/diagnostic facade; existing Natively element lifecycle can own a future
native equivalent without sharing Flutter internals. All 19 constructor fields
are listed above; public inherited Widget key follows its row.

Controller audit (raw_menu_anchor.dart:1021–1097):

| Member | Classification / reason |
| --- | --- |
| implicit MenuController() | N until attachment/presentation contract is admitted; do not expose a shell controller. |
| isOpen | N pending native observed state, including transitions, not last Dart command. Detached Flutter value is false. |
| open({Offset? position}) | N uniform existing-native-button opening at iOS 16 and UIBarButtonItem not established. The optional anchor-relative coordinate request is a separate unmapped contract. |
| close() | N for the complete facade pending bar-item completeness. Android presenter dismissal / UIButton.contextMenuInteraction.dismissMenu are concrete partial paths, not proof for both existing UIKit trigger paths. |
| closeChildren() | N current flat menu has no child hierarchy; no approved nested-native-controller mapping. |
| static maybeOf(BuildContext) | D later facade/controller association via existing inherited lookup; no dependency is established by Flutter's method. Requires admitting the controller first. |
| static maybeIsOpenOf(BuildContext) | N pending native open-state observation and inherited invalidation contract. Flutter's method establishes a dependency. |
| toString() | D ordinary diagnostics in a future admitted facade, not a presentation requirement. |

There is **no public dispose() or of()** on this pinned MenuController. An anchor
internally attaches/detaches it. An omitted MenuAnchor controller can be owned by
the anchor; a supplied controller is external, not disposed as a new ownership rule.
The recommendation introduces no such controller. FocusNode is a different owner.

## MenuItemButton — 17 parameters and relevant members

Pinned constructor: menu_anchor.dart:931–949. `child` is Widget? and optional in
the actual constructor despite prose describing it as required. The user supplies
it, so this discrepancy does not affect their example. Null onPressed disables.

| Parameter(s) | Classification / mapping assessment |
| --- | --- |
| key | D later native row facade: existing continuous row membership, with explicit reconciliation semantics still to define. |
| onPressed | D later native row facade: existing current guarded selection callback maps the essential nullable-callback disabled behavior. |
| onHover, requestFocusOnHover, onFocusChange, focusNode, autofocus | N pending a complete native row focus/event mapping. Compose offers row interaction observation, but UIAction does not expose an equivalent row View/focus association. requestFocusOnHover is an explicit policy, not automatically satisfied by native default traversal. |
| shortcut | D later native shortcut registration/labeling slice; existing Android MenuItem shortcuts and public UIKit key commands are candidates. Displaying a shortcut alone is insufficient. |
| semanticsLabel | D later native row accessibility facade using native content descriptions/accessibility labels; current NativeMenu uses required visible label as the accessible name. |
| style | N full Flutter row ButtonStyle not mapped; future subset needs native row-style assessment. Existing ButtonStyle applies to trigger only. |
| statesController | N pending native row state observation on both platforms; do not make Dart authoritative over native transient focus/press. The pinned type is MaterialStatesController?, the deprecated alias, not a newly invented parameter type. |
| clipBehavior | N Flutter row clipping contract; native row owns it. |
| leadingIcon | D later passive native row-content/resource facade; existing native icon resource is a path for Icon data only. Arbitrary leading controls require a separately approved rich-row mapping. |
| trailingIcon | N arbitrary trailing widget mapping unestablished; native check/submenu affordances are not that parameter. |
| closeOnActivate | D later row facade for true: existing native selection closes. false requires its own supported-platform/overflow assessment before admission; this audit does not accept it and ignore it. |
| overflowAxis | N Flutter row wrap/overflow layout policy not mapped to platform-owned native menu layout. |
| child | D later restricted native text-label projection; arbitrary Flutter row widget trees remain N. |

Matching fields follow those classifications. `enabled` getter (1057) is D with
the row facade and must equal onPressed!=null. createState/defaultStyleOf/
themeStyleOf/debugFillProperties: N Flutter State/theme-rendering facade. Native
theme defaults remain the native component's responsibility.

MenuItemButton.styleFrom — **26** parameters (1115–1142), also not currently
admitted as a static menu facade method:

| Parameters | Classification |
| --- | --- |
| iconColor | D later native row-style facade: existing explicit native image tint and clearing are a concrete path. |
| foregroundColor, backgroundColor, disabledForegroundColor, disabledBackgroundColor, iconSize, disabledIconColor, textStyle, overlayColor | N full cross-platform values unestablished: public Compose item styling does not establish equivalent UIKit UIAction text/background/size/per-state policy. Do not infer arbitrary styles from UIKit's destructive attribute or default disabled treatment. |
| shadowColor, surfaceTintColor, elevation | N exact Flutter shadow/surface semantics across native rows. |
| padding, minimumSize, fixedSize, maximumSize, side, shape, visualDensity, tapTargetSize, alignment | N full Flutter row geometry/shape ownership is not established across native menus. |
| enabledMouseCursor, disabledMouseCursor | N full native menu-row pointer policy unestablished on UIKit. |
| animationDuration, splashFactory | N Flutter ink/motion ownership. |
| enableFeedback | N equivalent explicit per-row native feedback policy unestablished across platforms. |

No row style parameter is newly admitted by this review. Only the known image-tint
path is deferred; other unestablished styling is not classified as deferred merely
because it could be investigated later.

## CheckboxMenuButton — all 15 parameters, matching properties and members

Pinned constructor: menu_anchor.dart:1349–1365. This complete audit was absent
from the earlier report. There is no leadingIcon, semanticsLabel, autofocus or
requestFocusOnHover parameter on this class. Do not borrow those names from
MenuItemButton.

| Parameter(s) | Classification / mapping assessment |
| --- | --- |
| key | D later native checked-row facade using continuous membership/identity. |
| value | D bool values in later checked-row facade: current native checked state and application-owned update are a concrete path. Null mixed state is N without a complete overflow/native mapping. |
| tristate | D false in that facade; true is N pending mixed-state support across visible and overflow paths. Do not silently convert null to false. |
| isError | N Flutter Checkbox error visual state has no approved UIKit/overflow checkmark equivalent. |
| onChanged | D later checked-row facade: exact type ValueChanged<bool?>?, required but nullable. Null disables. Callback receives the next value; an adapter must use current application state. Not the same signature as NativeMenuItem.onSelected. |
| onHover, onFocusChange, focusNode | N full native row focus/event mapping unestablished on UIKit, as for MenuItemButton. |
| shortcut | D later native shortcut slice, including actual activation. |
| style | N full Flutter checkbox/menu-row ButtonStyle mapping not approved. |
| statesController | N full native row-state observation unestablished; pinned type MaterialStatesController?. |
| clipBehavior | N Flutter row clipping policy. |
| trailingIcon | N arbitrary native trailing widget projection unestablished. |
| closeOnActivate | D true in later facade using current close-on-selection; false needs separate runtime/overflow assessment. Default is true. |
| child | D later restricted native label projection; constructor requires it but field is Widget?. Arbitrary rows remain N. |

`enabled` getter is D with that facade and equals onChanged!=null (1479).
Public build override (1482) is N as a Flutter rendering facade; native projection
can implement public semantics independently. StatelessWidget inheritance does
not authorize returning Flutter checkbox rendering inside the native menu.

Flutter transition semantics, independently read at 1485–1497:
- false → onChanged(true)
- true → onChanged(tristate ? null : false)
- null → onChanged(false)

Parent State changes value; CheckboxMenuButton does not retain/toggle it internally.
The default closeOnActivate=true is forwarded to MenuItemButton. A NativeMenu
checked command can preserve a bool toggle intent through application callbacks,
but that does not expose this Flutter API or its leading Checkbox appearance.

## PopupMenuButton — all 31 parameters and relevant properties/methods

Pinned constructor: popup_menu.dart:1329–1364. child and icon are mutually
exclusive by assertion. This class owns menu opening independently of any
IconButton.onPressed parameter; its enabled flag is the useful precedent.

| Parameter(s) | Classification / mapping assessment |
| --- | --- |
| key | D later native popup-button facade, using existing identity owner. |
| itemBuilder | D later value-entry native facade; map supported entries at activation time. Current immutable NativeMenu is not this callback contract. |
| initialValue | N current checked command is not Flutter's initial highlighted entry/alignment semantics. A native equivalent requires proof, not checked=true substitution. |
| onOpened, onCanceled | N complete native presentation/cancel lifecycle across existing UIKit paths unestablished. Selection/dismissal ordering must be defined before admission. |
| onSelected | D later value-entry facade using current guarded selection, with values/current callbacks and one result defined. |
| tooltip, padding, child, icon, iconSize, iconColor, enableFeedback, style | D later native popup-button facade using existing configured trigger projection/style subset. Current NativeMenuButton proposal is separately named. |
| elevation, shadowColor, surfaceTintColor | N exact Flutter menu elevation/shadow/tint semantics across native components. |
| menuPadding, borderRadius, splashRadius, shape, color, constraints, clipBehavior | N full Flutter popup/trigger painting, clipping or row geometry contract not established. Some limited public-native preferences may be separately admitted; this is not authority to ignore explicit values. |
| offset, position | N exact Flutter trigger-relative under/over positioning policy; native anchor fitting does not promise these coordinates. |
| enabled | D later native popup-button facade; false disables trigger/appearance and does not invoke itemBuilder/onSelected/onCanceled. NativeMenuButton proposes this separate-enabled concept without claiming the class. |
| useRootNavigator, routeSettings | N Flutter popup route/navigation contract; no second navigation coordinator. |
| popUpAnimationStyle | N Flutter animation ownership; native menu motion remains native. |
| requestFocus | N uniform explicit native popup focus policy not established; native defaults alone are not explicit-policy support. |

All matching fields follow their parameter classification. createState and
PopupMenuButtonState subtype: N Flutter State facade. Public showButtonMenu() is
N pending full programmatic native opening mapping, for the same existing UIKit
paths/oldest-runtime reason as MenuController.open. The State's standard lifecycle,
build and diagnostic overrides do not add an approved application presentation
API. There is no public isMenuExpanded property; _isMenuExpanded is private.

Existing PopupMenuEntry, PopupMenuItem, CheckedPopupMenuItem and showMenu audits
in ../api-audit.md are reused as unchanged alternatives, **not** newly admitted.
The correction recommends none of those constructors and makes no PopupRoute/
Future result or value-entry compatibility claim.

## Reproduction and limits

For each pinned file, read without switching the SDK:

```sh
git -C /Users/binemmanuel/development/flutter show d3b14c876900e553bc736ca19295fc09e3853e8e:packages/flutter/lib/src/material/icon_button.dart
git -C /Users/binemmanuel/development/flutter show d3b14c876900e553bc736ca19295fc09e3853e8e:packages/flutter/lib/src/material/menu_anchor.dart
git -C /Users/binemmanuel/development/flutter show d3b14c876900e553bc736ca19295fc09e3853e8e:packages/flutter/lib/src/widgets/raw_menu_anchor.dart
git -C /Users/binemmanuel/development/flutter show d3b14c876900e553bc736ca19295fc09e3853e8e:packages/flutter/lib/src/material/popup_menu.dart
```

The audit verifies source shape and explains native mapping boundaries. It does
not claim runtime conformance, new native availability, visual acceptance or a
compiled replacement facade. Existing API audit classifications outside this
scoped correction are not silently rewritten, including concurrent centerTitle
work. Any conflict must be resolved by the owning approved specification, not
this review's historical cross-reference.

Intentional deviations in the recommended native API: separate explicit widget;
native defaults/placement/motion/accessibility; check-marked application commands;
snapshots with current callback authority; visible Android Compose versus
AppCompat overflow. **Null onPressed enabling IconButton is an incompatibility to
fix, not one of the retained intentional deviations.**

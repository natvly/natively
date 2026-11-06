# Body anchors and SubmenuButton: pinned API delta

**E1–E4 approved; experimental implementation, acceptance incomplete.** 2026-11-04.

Flutter API verified: MenuAnchor, MenuController, MenuItemButton,
CheckboxMenuButton (reuse completed inventory), SubmenuButton (complete new audit).
Flutter baseline: Flutter3.47.2 / Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`; local independent SDK
`/Users/binemmanuel/Projects/flutter-3.47.2-oracle` (same verified framework revision; the earlier /tmp SDK is no longer present). Source: packages/flutter/lib/src/material/menu_anchor.dart.

The [existing complete audit](../api-compatibility-review-2026-11-04/baseline-audit.md)
and [approved surface delta](../api-compatibility-review-2026-11-04/menu-anchor-surface.md)
are reused, not replaced. Their classifications for all 19 MenuAnchor parameters,
17 MenuItemButton parameters, 15 CheckboxMenuButton parameters, controller members,
style helpers and ordinary buttons remain except the exact changes below.

A = **approved experimental subset**, implemented under E1–E4; runtime acceptance remains incomplete.
D = deferred with a named native implementation slice. N = not admitted. Fields
corresponding to constructor parameters have the identical classification.

## Changes to existing menu classes

| Public member / scope | Previous | Proposed |
| --- | --- | --- |
| MenuAnchor builder/child placement | One eligible AppBar terminal button | A: existing eligible body IconButton, TextButton/TextButton.icon and composed IconButton under E2, plus existing AppBar. No arbitrary region or multiple anchors. |
| MenuAnchor.menuChildren | Direct flat declarations | A: recursive MenuItemButton / CheckboxMenuButton / SubmenuButton only. No arbitrary row widget. |
| MenuController.closeChildren() | Attached flat no-op | Flat no-op retained; N for hierarchical anchors, explicit development UnsupportedError. UIKit child-only dismissal is unestablished. |
| MenuController open/close/isOpen, lookup and ownership | Approved bounded native root semantics | Unchanged, now including body anchors; root observation only, not child navigation state. |
| MenuItemButton / CheckboxMenuButton signatures and fields | Approved bounded declarations | Unchanged, also valid inside SubmenuButton. Current callback/value, disabled behavior and closeOnActivate=true retained. |
| IconButton / TextButton / Button constructors and variants | No nativeMenu | Unchanged. Null onPressed disables; no ordinary-button menu property, public or internal configuration. |
| IconButton.icon/selectedIcon composed body content | AppBar-only subtree contract | A under E2: same passive live composition, finite body constraints, native whole-button fitting. No new avatar API. |

No untouched baseline field is newly admitted by a change of placement. In
particular MenuAnchor style, alignmentOffset, reservedPadding, layerLink,
clipBehavior, anchorTapClosesMenu, consumeOutsideTap, crossAxisUnconstrained,
useRootOverlay, animated and onAnimationStatusChanged remain N; childFocusNode
remains D for its existing named native focus-association slice.

## SubmenuButton — every pinned constructor parameter/property

Source: menu_anchor.dart:1747–1901; private enabled derivation at2055. There are
**21 parameters including key**. There is no enabled or onPressed parameter,
no public enabled getter, and no leaf-selection callback on this class.

| Parameter / pinned type and default | Class | Proposed behavior / reason |
| --- | --- | --- |
| key: Key? | A | Ordinary keyed declaration Element identity and continuous membership. |
| onHover: ValueChanged<bool>? | N | No established public UIKit UIAction/UIMenu row hover observation. |
| onFocusChange: ValueChanged<bool>? | N | No established UIKit submenu-row focus event equivalent. |
| onOpen: VoidCallback? | N | Public child-specific UIKit presentation observation unestablished. Root lifecycle does not imply child lifecycle. |
| onClose: VoidCallback? | N | Same child-specific observation limitation; never infer from focus. |
| controller: MenuController? | N | No established public UIKit programmatic child drilling/dismissal/isOpen mapping. |
| style: ButtonStyle? | N | Complete Flutter row style/state facade has no approved native mapping. |
| menuStyle: MenuStyle? | N | Native popup appearance/sizing/placement; no full facade. |
| alignmentOffset: Offset? | N | Exact Flutter-origin placement not mapped; native position provider/UIKit owns edge fitting. |
| clipBehavior: Clip = Clip.hardEdge | N | Native clipping, no Flutter clipping contract. Omitted default is not an accepted override. |
| focusNode: FocusNode? | N | Native UIMenu row has no associated public Natively View focus node. |
| statesController: MaterialStatesController? | N | Exact pinned type verified; no full native transient-row-state observer. |
| leadingIcon: Widget? | A | Same supported Icon resource/direction/tint projection as MenuItemButton; no arbitrary controls/geometry. Clearing restores native defaults. |
| trailingIcon: Widget? | N | Arbitrary trailing widget is not native submenu affordance. |
| submenuIcon: WidgetStateProperty<Widget?>? | N | Native arrow/affordance and its states stay platform-owned. |
| useRootOverlay: bool = false | N | No Flutter Overlay renderer or overlay-stack choice. |
| hoverOpenDelay: Duration = Duration.zero | N | Do not implement delay timers or claim exact hover equivalence. Native component behavior is retained. |
| animated: bool = false | N | Native motion always native; do not accept false while claiming Flutter no-animation semantics. |
| onAnimationStatusChanged: ValueChanged<AnimationStatus>? | N | No synthetic Flutter transition status facade. |
| menuChildren: required List<Widget> | A | Recursive admitted declarations; empty disables, nonempty enables even if all children disabled. Application State may retain a list while supplying [] to disable the branch. |
| child: required Widget? | A | Nonnull, nonempty plain Text label only; null/styled arbitrary row subtree not admitted. |

createState (1904), defaultStyleOf (1911), themeStyleOf (1917),
debugDescribeChildren (2018), debugFillProperties (2026), Flutter State/diagnostic
types and rendering/subtyping parity: N. Existing Widget key/runtime identity and
ordinary Natively diagnostic identity remain available; they are not a claim of
Flutter State subclass equivalence. The proposed facade's three fields
(leadingIcon, menuChildren, child) are public read-only fields with these same
restrictions; key is inherited. The other pinned fields remain classified N above.

## SubmenuButton.styleFrom — all 26 parameters

Source: menu_anchor.dart:1957–2015. The helper is N as a whole; no style facade is
introduced. A known icon-tint path is D for a later **native row-style facade**
slice; explicit Icon.color is admitted separately now and does not admit styleFrom.

| Parameter | Class | Reason |
| --- | --- | --- |
| foregroundColor | N | Entire text/icon state styling not mapped. |
| backgroundColor | N | Native row surface ownership. |
| disabledForegroundColor | N | Native disabled treatment. |
| disabledBackgroundColor | N | Native disabled surface. |
| shadowColor | N | Native popup/row surface. |
| surfaceTintColor | N | Native surface treatment. |
| iconColor | D | Later native row-style facade using existing resource tint; not this helper. |
| iconSize | N | Native row metrics. |
| disabledIconColor | N | Native disabled resource treatment. |
| textStyle | N | Flutter text/layout/style facade not mapped. |
| overlayColor | N | Native interaction feedback. |
| elevation | N | Native popup surface. |
| padding | N | Native row insets. |
| minimumSize | N | Native row sizing. |
| fixedSize | N | Native row sizing. |
| maximumSize | N | Native row sizing. |
| enabledMouseCursor | N | No cross-platform UIAction cursor-state mapping. |
| disabledMouseCursor | N | Same native cursor limitation. |
| side | N | Native row shape/surface. |
| shape | N | Native row shape. |
| visualDensity | N | Native metrics. |
| tapTargetSize | N | Native input/accessible target sizing. |
| animationDuration | N | Native motion. |
| enableFeedback | N | Native interaction/feedback policy. |
| alignment | N | Flutter row layout alignment not mapped. |
| splashFactory | N | No Flutter/custom splash rendering. |

## Conformance and intentional deviations

Fresh independent pinned Flutter oracle: **2 tests passed**, archived under
oracle/. It verifies constructor defaults, actual body MenuAnchor with nested
checkbox/disabled declarations, root/child observation and descendant-only
closeChildren while leaving root open. It is not a Natively conformance pass.

Intentional deviations: restricted declarations/plain labels; native surfaces,
motion, placement and keyboard navigation; root lifecycle observed asynchronously;
no programmatic child controller/observation; closeChildren explicitly unadmitted
for hierarchical anchors. No arbitrary widgets, tristate, persistent selection,
full styles or custom row focus/hover policy. Live body composition is constrained
and passive. Runtime admission remains separate, especially iOS16–17.3.

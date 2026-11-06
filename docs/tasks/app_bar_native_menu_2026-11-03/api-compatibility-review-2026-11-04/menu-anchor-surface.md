# Decision delta to the complete pinned API audit

**D1–D4 approved by the owner, implemented experimentally; admission acceptance incomplete.** 2026-11-04.

The complete classification below remains authoritative for the bounded subset. Actual iOS16–17.3 acceptance is still required; Phase15 remains open.
The [complete audit](baseline-audit.md) remains the historical inventory of all
baseline constructors/properties. This document corrects only the classifications
that the concrete native-controller investigation changes. No broad re-audit or
new baseline. Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

P = approved bounded experimental implementation (acceptance pending), originally proposed admission for the **bounded native AppBar path**, including current
callback activation from automatic overflow, with runtime admission still gated by the acceptance below. D = deferred to a named later native
slice with a concrete path. N = not admitted by this proposal. The selected real-bar overflow and UIKit edit-wrapper fallback are detailed in
[the consolidated decision](two-decisions.md). Actual fallback execution on iOS
16–17.3 remains a cross-floor admission gate. A missing parameter is never proof
that no native path can exist.

## Exact proposed constructor/member surface

These are signature declarations, not production code or a promise of Flutter
State/rendering subtype compatibility. Ordinary button constructors gain nothing.
The restricted declarations are Natively Widgets with ordinary declaration
Elements; they do not admit Flutter's StatefulWidget menu-row implementation or
arbitrary children. MenuAnchor uses ordinary Natively StatefulWidget lifecycle.

```dart
typedef MenuAnchorChildBuilder = Widget Function(
  BuildContext context,
  MenuController controller,
  Widget? child,
);

// MenuAnchor: StatefulWidget
const MenuAnchor({
  Key? key,
  MenuController? controller,
  VoidCallback? onOpen,
  VoidCallback? onClose,
  required List<Widget> menuChildren,
  MenuAnchorChildBuilder? builder,
  Widget? child,
});

// MenuController: no dispose(), of(), toggle(), or Listenable contract.
MenuController();
bool get isOpen;
void open();
void close();
void closeChildren();
static MenuController? maybeOf(BuildContext context);
static bool? maybeIsOpenOf(BuildContext context);
String toString();

// MenuItemButton: restricted native declaration, not a standalone button.
const MenuItemButton({
  Key? key,
  VoidCallback? onPressed,
  Widget? leadingIcon,
  bool closeOnActivate = true,
  Widget? child,
});
bool get enabled; // onPressed != null

// CheckboxMenuButton: restricted native declaration.
const CheckboxMenuButton({
  Key? key,
  required bool? value,
  required ValueChanged<bool?>? onChanged,
  bool closeOnActivate = true,
  required Widget? child,
});
bool get enabled; // onChanged != null
```

Each enabled getter belongs to its preceding declaration class. Re-reading the
decision-relevant pinned source found an omission in the earlier audit:
CheckboxMenuButton also has enabled (menu_anchor.dart:1479), and is a
StatelessWidget, not a StatefulWidget. These facts are corrected here.
Constructor fields corresponding to every P parameter are P with the same
restrictions. Widget key follows existing identity rules. Constructor spelling,
requiredness and nullability match the pinned subset; the intentionally smaller
`open()` omits the baseline's optional position parameter entirely.

## MenuAnchor: all 19 baseline parameters/properties

| Baseline entry | Classification / exact proposed consequence |
| --- | --- |
| key | P existing compatible anchor/State identity. |
| controller | P at most one attachment; omitted controller internally owned; replacement detaches, no dispose API. |
| childFocusNode | D native trigger-to-menu directional focus association slice. Existing trigger focusNode remains usable, but UIKit return/arrow policy is not established as this exact parameter. Do not accept and ignore it. |
| style | N full MenuStyle; no new type/constructor admitted. Native defaults and existing explicit trigger/icon tint remain. |
| alignmentOffset | N exact Flutter-origin positioning; native position provider/UIKit owns fitting. |
| reservedPadding | N exact native equivalent unestablished. |
| layerLink | N Flutter layer ownership has no approved native-layer-link contract. |
| clipBehavior | N Flutter menu clipping; native owns popup clipping. |
| anchorTapClosesMenu | N deprecated Flutter tap-region policy, not native dismissal equivalence. |
| consumeOutsideTap | N Flutter outside-tap propagation/gesture-arena policy. |
| onOpen | P latest callback on actual native opening observation, asynchronously delivered. No fabricated success. |
| onClose | P latest callback on observed native dismissal completion while still attached. No callback after owner disposal. Timing differs from Flutter overlay hiding. |
| crossAxisUnconstrained | N Flutter overlay layout ownership. |
| useRootOverlay | N no Flutter Overlay renderer/stacking selection. |
| animated | N Flutter default=false and optional animation contract; native motion always native. Never accept false and silently animate as if compatible. |
| onAnimationStatusChanged | N no Flutter AnimationStatus facade over native transitions. |
| menuChildren | P only direct admitted declarations, flat and nonempty labels; empty list intentionally presents nothing. Full arbitrary widgets/nesting are N. |
| builder | P exact typedef; normal build plus rebuild on observed open-state/controller changes; exactly one eligible terminal button. |
| child | P passed through unchanged to builder, or used as trigger when builder is absent. At least builder or child must resolve an eligible button. |

MenuAnchor createState and ordinary Natively State lifecycle: P. Flutter State
type identity, debugDescribeChildren/debugFillProperties and Flutter diagnostic
objects: N; existing Natively diagnostics only. No additional method from memory.

## MenuController: complete relevant public surface

| Baseline entry | Classification / exact proposed consequence |
| --- | --- |
| implicit MenuController() | P no-argument instance; no native object before attachment. |
| isOpen | P latest confirmed native presentation observation; false detached; true through exit until disposal/completion; not synchronous request intent or settled animation state. |
| open({Offset? position}) | P zero-argument open() only; position is N and absent from proposed signature. No custom native-anchor coordinate promise. Disabled/empty/concealed or removed owner cannot open. A current overflow action uses its real attached AppBar when its button is not visible; no hidden synthetic anchor. |
| close() | P native request; harmless detached/closed. |
| closeChildren() | P intentional no-op for admitted flat menus, attached-anchor precondition. There are no application child menus to close. This does not back out of the internal UIKit fallback wrapper; close() dismisses that complete presentation. This is not a no-op for essential actions. |
| static maybeOf(BuildContext) | P inherited nearest lookup without dependency. |
| static maybeIsOpenOf(BuildContext) | P nullable lookup with dependency, invalidated by native observations. |
| toString() | P ordinary Natively diagnostic identity, no exact Flutter string promise. |

Native timing, disabled-trigger restriction, repeated-open idempotence, ignoring
requests during application-menu closing, real-bar anchoring for overflow and the
UIKit native fallback wrapper step are owner-approved intentional deviations, not
Flutter conformance claims. Whole-trigger enabled state belongs to the existing
button; MenuAnchor has no invented enabled field.

## MenuItemButton: all 17 baseline parameters/properties

| Baseline entry | Classification / exact proposed consequence |
| --- | --- |
| key | P keyed declaration Element identity/continuous membership token. |
| onPressed | P null disables; current callback on authorized selection once. |
| onHover | N exact UIKit UIAction row observation unestablished. |
| requestFocusOnHover | N explicit policy not equivalent to platform defaults. |
| onFocusChange | N exact native row focus event contract unestablished. |
| focusNode | N no equivalent public focusable UIAction row View association established. |
| autofocus | N row focus request mapping unestablished. |
| shortcut | D later native shortcut slice, actual activation plus labels. |
| semanticsLabel | D later row accessibility-name override slice, public native mapping must be verified; current label is native accessible name. |
| style | N full row ButtonStyle; no new style acceptance. |
| statesController | N UIKit row transient-state observation unestablished; pinned type is MaterialStatesController?, not a different invented signature. |
| clipBehavior | N native row clipping is platform-owned. |
| leadingIcon | P only existing supported Icon resources/color projection. Arbitrary leading controls N. Non-default resource options outside the current row projection fail clearly. |
| trailingIcon | N arbitrary widget placement, not the native checked/submenu affordance. |
| closeOnActivate | P true only. False N; reject explicitly rather than ignoring. |
| overflowAxis | N Flutter row layout/wrap policy not mapped. |
| child | P signature remains optional Widget?, but this native slice requires nonnull nonempty plain Text. Null/arbitrary subtree/style-dependent layout not admitted. |

Public enabled getter: P and exactly onPressed!=null. createState,
defaultStyleOf, themeStyleOf, debugFillProperties and Flutter row State/rendering
subtyping: N. This is deliberately a constructor/observable-native subset.
MenuItemButton.styleFrom is **not admitted**; all 26 parameter classifications
in the complete audit remain unchanged (known iconColor path deferred as a style
facade, not silently added). Explicit Icon.color is a different existing API.

## CheckboxMenuButton: all 15 baseline parameters/properties

| Baseline entry | Classification / exact proposed consequence |
| --- | --- |
| key | P ordinary keyed declaration continuity. |
| value | P bool values only, baseline type bool? retained; null N. Current value controls next callback value. |
| tristate | N true; default false behavior is the proposed subset, no constructor parameter admitted. |
| isError | N no approved error checkbox visual/semantic mapping across native menu paths. |
| onChanged | P required nullable ValueChanged<bool?>?; null disables; false→true / true→false from current declaration. |
| onHover | N exact native row observation unestablished. |
| onFocusChange | N exact native row focus event contract unestablished. |
| focusNode | N same UIKit native row association limitation. |
| shortcut | D later native shortcut registration slice. |
| style | N full checkbox/row ButtonStyle. |
| statesController | N full native row state observation. |
| clipBehavior | N Flutter clipping semantics. |
| trailingIcon | N arbitrary native trailing widget mapping. |
| closeOnActivate | P true only; false N and explicitly rejected. |
| child | P required Widget? signature, nonnull nonempty plain Text admitted. |

Public enabled getter: P, exactly onChanged!=null. Baseline build and
StatelessWidget/rendering/diagnostic subtype parity: N in this restricted
declaration proposal. There is no baseline CheckboxMenuButton.createState.
**No leadingIcon,
semanticsLabel, autofocus or requestFocusOnHover parameter exists on this pinned
class.** The visual checkbox becomes the actual platform checked-menu affordance;
application checked state/callback intent is retained, Flutter drawing is not.

## Unchanged APIs and pre-admission removals

IconButton's four constructors and styleFrom retain the complete audit and settled
null-disabled correction. TextButton/TextButton.icon and Button lose the new
nativeMenu extension and keep their pre-menu contracts; this assessment admits no
other parameters or behavior changes to those ordinary controls.

PopupMenuButton's 31 parameters, State/showButtonMenu and the previously audited
PopupMenuEntry/PopupMenuItem/CheckedPopupMenuItem/showMenu remain unadmitted with
the complete audit's classifications. Public programmatic evidence for a modern
UIButton is not approval of all their result, routing, positioning and older-OS
contracts.

The earlier NativeMenu/NativeMenuItem/IOSNativeMenuElementSize exports are
pre-admission task work. Their native descriptor/presenter implementations are
retained. Their public usage has been removed under the owner-approved D1–D4 migration.
preferredElementSize has no admitted replacement property: D5 was not approved. Do not invent Flutter MenuStyle properties to disguise it.

## Approved native fallback / overflow consequences (runtime acceptance pending)

The constructor/member surface above is unchanged by the two-decision resolution.
The ordinary button callback remains the only primary activation authority, also
when selected from AppCompat overflow or UIKit More. It may decline to open.
Programmatic open does not invoke that callback and uses the same eligibility
and native source selection. Parent overflow alone is not isOpen.

Visible Android uses its actual retained View; overflown Android uses the real
Toolbar with the same Expressive presenter. Visible UIKit >=17.4 uses configured
UIButton/public performPrimaryAction; earlier UIKit uses public edit interaction
on that actual button. UIKit overflow uses public edit interaction on the real
UINavigationBar. Edit fallback has one non-inline native wrapper titled from the
existing nonempty semantic trigger label; application declarations stay flat.
The wrapper and rows are a single observed presentation; native submenu traversal
does not fire a second onOpen. closeChildren's intentional flat-hierarchy no-op
also does not navigate the wrapper. No new menu title/style/position field.

Omitted native properties retain defaults; clearing restores them. No full
MenuStyle/row ButtonStyle is admitted. UIKit element-size public exposure remains
separate: .large did not restore flat-edit check/icons and is not required by
the selected wrapper. Existing supported explicit icon tint remains native.

No older-iOS essential-action no-op or floor change is selected. Public availability
(iOS16) and compile success are distinct from runtime acceptance: iOS16–17.3
nested-edit checks/icons/disabled selection, no-tap open/close, native AX and More
handoff must pass before admitting that runtime promise. See the consolidated
platform table, examples and regressions in [two-decisions.md](two-decisions.md).

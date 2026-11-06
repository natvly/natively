# Direct native toolbar activation — proposal, not approval

2026-11-04. Assessment only. F1 is rejected/closed. F2 is unapproved and untouched.
This does not amend the accepted contract until the owner approves the decisions below.

## Recommendation and exact tradeoff

Use a distinct **Natively extension**, provisionally `NativeToolbarMenu`, for a
native-primary toolbar menu. Reuse the existing MenuAnchor declaration/descriptor,
membership, event validation and AppBar owners behind that facade. Do not alter
ordinary IconButton representation, callbacks, constructors or disabled semantics.
Keep the bounded Flutter-shaped MenuAnchor/MenuController API for mappings that
actually support its callback-controlled imperative contract. Do not silently
select native-primary semantics for an ordinary MenuAnchor.

The reason for this separate entry is semantic, not implementation effort:
`UIBarButtonItem.menu` with no primary action opens directly but does not run an
application trigger callback that can decline. Adding a primary action changes
short-tap behavior, while long press can still open the menu. The item does not
expose an owned interaction/delegate or public equivalent of UIButton's imperative
primary action. Full controller observability/control is therefore **not admitted
for this direct toolbar-item mapping**. This is a conclusion about the reviewed
public mapping, not a claim that every possible UIKit presentation API is impossible.

A `MenuAnchor.nativePrimary` constructor was considered. It would leave the same
class's controller/builder/lifecycle properties and inherited controller lookups
conditionally unavailable, and would still need a non-button trigger declaration.
A distinct explicitly native surface makes that incompatibility visible. The
previous generic NativeMenuButton proposal is not being treated as approved.

## Exact proposed public surface

Signature proposal only; none of this class exists or is executable today:

```dart
// NativeToolbarMenu extends Widget. AppBar leading/actions only.
const NativeToolbarMenu.icon({
  Key? key,
  required Icon icon,
  required String semanticLabel,
  bool enabled = true,
  required List<Widget> menuChildren,
});
const NativeToolbarMenu.image({
  Key? key,
  required ImageProvider image,
  required Size imageSize,
  required String semanticLabel,
  bool enabled = true,
  required List<Widget> menuChildren,
});
```

The class has immutable corresponding configuration getters, with icon/image/
imageSize nullable when the other variant is selected; key follows Widget.
`createElement()` uses the existing AppBar control/declaration ownership. No
public controller, builder, onPressed, onOpen, onClose, isOpen, style, arbitrary
child, implicit rasterization or additional constructor is proposed.

- Native activation is unconditional when enabled with nonempty admitted rows.
  `enabled=false` disables the entire native trigger. Null row callbacks disable
  individual rows. Empty declarations disable the trigger; no blank active popup.
- `semanticLabel` is required, nonempty native accessibility naming/tooltip intent.
  It is a **Natively parameter**, not a remembered Flutter constructor member.
- `icon` admits the existing supported resource/color/direction subset, not a new
  arbitrary Widget or geometry facade. Omission/clearing of explicit icon color
  restores native defaults. Initial proposal uses native ordinary toolbar appearance;
  it does not admit full IOSButtonStyle/Flutter ButtonStyle here.
- ImageProvider reuses the existing AssetImage/MemoryImage/FileImage/NetworkImage
  source vocabulary and scale; imageSize must be finite and positive, application
  supplied. Aspect-fit centered image production into that content extent uses
  public native image APIs and original colors. This is **explicit static resource
  projection**, not rasterization of Widget descendants. There is no 28pt default.
  Provider replacement clears old pixels and cancels/invalidates old work. Missing
  resources retain diagnostics. Switching constructors replaces the image with
  the current glyph on the same compatible item; removing the widget clears the
  resource and association. No nullable empty-image constructor is proposed.
- Loading/failed resources cannot hide essential actions: retain the native textual
  semanticLabel as the visible native fallback until an image is available. This
  is a proposed **public fallback decision**, not existing behavior. It changes
  intrinsic fitting according to native text/image content; no forced frame.
- menuChildren admits exactly the existing flat MenuItemButton/CheckboxMenuButton
  subset, with current callback/membership checks. No groups, submenus, persistent
  rows, custom row layout, tristate or new style admission.
- UIKit uses the existing retained system UIBarButtonItem, primaryAction/target/
  action nil, and UIMenu. Android uses the existing native AppBar button/View and
  Compose Expressive presenter, with native activation owned by this declaration.
  No ordinary Dart button callback is synthesized or intercepted.
- There is no programmatic open/close or presentation-state promise on this facade.
  Native user dismissal remains available. Do not manufacture lifecycle from
  deferred menu evaluation, focus, application activity or selection callbacks.
- Disabling or updating an owner may leave an already-visible native snapshot
  open; selection still validates current owner, membership and enabled state.
  There is no immediate close-on-disable promise. Removal invalidates authority
  immediately; native item removal dismissed the two executed runtime probes,
  without furnishing a public dismissal-completion observation.

## Proposed Dart examples (not current support)

Each fragment belongs directly in an AppBar leading/actions slot. Variables and
callbacks are application state. `Icon.adaptive`, Icon resources, Text and row
constructors retain their existing audited restrictions.

```dart
NativeToolbarMenu.icon(
  semanticLabel: 'Task options',
  enabled: enabled,
  icon: const Icon.adaptive(
    material: Icons.more_vert,
    sfSymbol: SFSymbols.ellipsis,
  ),
  menuChildren: [
    CheckboxMenuButton(
      value: showCompleted,
      onChanged: onShowCompletedChanged,
      child: const Text('Show Completed'),
    ),
    const MenuItemButton(onPressed: null, child: Text('Export…')),
  ],
)
```

```dart
NativeToolbarMenu.image(
  semanticLabel: 'Account options',
  image: const AssetImage('assets/avatar.png'),
  imageSize: const Size(28, 28), // This application's choice.
  menuChildren: [
    MenuItemButton(onPressed: onOpenProfile, child: const Text('Profile')),
    MenuItemButton(onPressed: onSignOut, child: const Text('Sign out')),
    const MenuItemButton(onPressed: null, child: Text('Export…')),
  ],
)
```

```dart
NativeToolbarMenu.icon(
  enabled: false, // Disables the whole native menu trigger.
  semanticLabel: 'Task options',
  icon: const Icon.adaptive(
    material: Icons.more_vert,
    sfSymbol: SFSymbols.ellipsis,
  ),
  menuChildren: [
    MenuItemButton(onPressed: onOpenProfile, child: const Text('Profile')),
  ],
)

// An ordinary button remains ordinary and disabled, with no menu association.
const IconButton(
  onPressed: null,
  icon: Icon.adaptive(material: Icons.more_vert, sfSymbol: SFSymbols.ellipsis),
)
```

Programmatic control is a different existing contract. This working-shaped
fragment uses an **explicit configured control**, on the established UIKit17.4+
visible-button path and Android; it is not a direct UIBarButtonItem.menu example.
Keep controller in the containing State, not recreated in build. A second ordinary
button can call controller.open()/close() without invoking the trigger callback.
Runtime and overflow eligibility must be checked against the admitted capability;
the rejected edit-wrapper fallback is not presented as a supported substitute.

```dart
final menuController = MenuController(); // Field in the containing State.

// AppBar action; explicit native glass configuration already requires hosting.
MenuAnchor(
  controller: menuController,
  menuChildren: [
    CheckboxMenuButton(
      value: showCompleted,
      onChanged: onShowCompletedChanged,
      child: const Text('Show Completed'),
    ),
    const MenuItemButton(onPressed: null, child: Text('Export…')),
  ],
  builder: (context, controller, child) => IconButton(
    ios: const IOSButtonStyle(appearance: IOSButtonAppearance.glass),
    tooltip: 'Task options',
    onPressed: enabled ? controller.open : null,
    icon: const Icon.adaptive(
      material: Icons.more_vert,
      sfSymbol: SFSymbols.ellipsis,
    ),
  ),
)

// Elsewhere in that State's widget tree; native open is asynchronous.
TextButton(onPressed: enabled ? menuController.open : null,
  child: const Text('Open task options'))
TextButton(onPressed: menuController.close, child: const Text('Close menu'))
```

No dispose() is invented. This does not resolve existing configured avatar fitting
or extend this imperative mapping to older UIKit/system-item/More paths.

## Complete affected API classification

Pinned Flutter **3.47.2 / Dart3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Reuse the complete
[19-parameter MenuAnchor, complete MenuController, 17-parameter MenuItemButton and
15-parameter CheckboxMenuButton audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md)
and [complete IconButton / PopupMenuButton audit](../../api-compatibility-review-2026-11-04/baseline-audit.md).
Decision-specific constructors/members were checked again against git-show of the
pinned material/menu_anchor.dart and widgets/raw_menu_anchor.dart. Installed SDK
HEAD is not the baseline.

| Surface, including corresponding properties | Classification in this proposal |
| --- | --- |
| NativeToolbarMenu.icon: key, icon, semanticLabel, enabled, menuChildren (all5) | Proposed experimental Natively extension, **approval required**; no Flutter class/signature fidelity claim. |
| NativeToolbarMenu.image: key, image, imageSize, semanticLabel, enabled, menuChildren (all6) | Same; explicit native static-image content projection is a new hosting contract. |
| New class corresponding getters/createElement, ordinary diagnostic identity | Proposed ordinary Natively Widget lifecycle; no Flutter rendering/subtype claim. |
| MenuAnchor all19 baseline entries and createState | Existing audit unchanged; **none** becomes newly admitted for native-primary activation. controller/builder/onOpen/onClose are deliberately absent from new class. |
| MenuController constructor/isOpen/open({position})/close/closeChildren/maybeOf/maybeIsOpenOf/toString | Existing bounded audit unchanged; all control/observation is **not admitted on native-primary toolbar facade**, not a no-op. No position, toggle, dispose or Listenable added. |
| MenuItemButton all17 + enabled/styleFrom26 and diagnostic/State APIs | Existing bounded audit unchanged; onPressed null disabled, Text labels, supported Icon leading resource, closeOnActivate=true. Other entries retain D/N classification. |
| CheckboxMenuButton all15 + enabled/build/diagnostics | Existing audit unchanged; bool-only value, nullable onChanged, current inverse value callback, native check affordance. |
| IconButton four constructors26 each/styleFrom26/properties | Existing complete audit and null-disabled behavior unchanged; no menu property. |
| PopupMenuButton31/State/showButtonMenu and PopupMenuEntry families | Existing audit unchanged; no new admission. Does not fit faithfully merely because it opens a menu. |
| ImageProvider and four existing concrete sources | No constructor/member changes; new target use proposed. Existing image source scale/URI, cancellation/errors reused. Flutter Image widget remains not admitted. |

No native-primary builder taking a fake MenuController is proposed. Live composed
initials/badges/subtrees remain under ADR0045; this static-image proposal neither
flattens them nor changes their State, accessibility or native identity contracts.

## Decisions requiring approval

**T1:** Add the explicitly native-primary facade above; give up pre-open veto and
imperative/lifecycle facade **only for that entry**. Preserve ordinary buttons and
callback-controlled MenuAnchor; do not reclassify their semantics silently.

**T2:** Admit static ImageProvider→native toolbar image projection, explicit finite
content size, aspect-fit/original colors, source lifecycle and visible native text
fallback while unavailable. Reuse loading ownership rather than taking a snapshot
of composition. This is separate from the controller decision.

**T3:** For native-primary items entering overflow, project their UIMenu as the
item/group menuRepresentation, producing native submenu traversal from More.
AppCompat automatic overflow remains AppCompat; native-primary Android submenu
rows use that native overflow rather than spawning a detached Expressive popup.
Visible Android still uses approved Compose Expressive. Approve the resulting
visual/interaction distinction explicitly. No trigger callback to call/veto.

**T4:** Reuse current JSON/property transport, but negotiate new menu capability3
and version3 descriptors with activation=`nativePrimary` or `callbackControlled`.
Existing v2 callbacks remain unchanged; old hosts must not silently interpret a
native-primary trigger as an ordinary disabled button. Add native image resource
properties through existing property mutations/measurement ownership; no new ABI
opcode, renderer or transport. Exact wire schema/tests must accompany the ADR
amendment before implementation. Keep capability checks and application alternatives
explicit; no new OS floor, action-dropping no-op or rejected edit-wrapper fallback.

T1–T4 are proposals, **not owner-approved architecture**. If the owner instead
requires one class with full imperative control for system items, that requirement
remains unresolved under this reviewed public mapping; do not substitute F1/F2.

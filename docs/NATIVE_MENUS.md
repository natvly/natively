# Native MenuAnchor menus (experimental)

MenuAnchor/MenuController and admitted MenuItemButton, CheckboxMenuButton and
SubmenuButton declarations are available on Android API24+ and **iOS17.4+**.
Natively's framework minimum remains iOS16. On iOS16–17.3 the host reports menu
capability0: there is no admitted visible-trigger fallback or silent no-op.
Choose a meaningful application alternative before constructing an anchor.

Use the existing public `NativeControlRootElement.measurementContext` snapshot
from `package:natively_widgets/natively_widgets.dart`. Bootstrap seeds it before
application build. `appBarMenuVersion` known2/3/4/5 permits flat AppBar menus; body
anchors/submenus require3/4/5. Styled MenuItemButton declarations require4/5. Destructive commands require5. AppBar button hosting1 remains required; composed body
content additionally requires subtree2 and NATM/NATR23. Unknown versions are not
forward-compatible guesses. The snapshot's platform is1 for UIKit and2 for Android.
This lower-level snapshot is not exported by the canonical `natively` facade.

The [complete executable application example](tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/examples/availability_fallback.dart)
checks the actual snapshot and runtime before building MenuAnchor. It presents
Show Completed as a checked menu action with disabled Export on admitted hosts;
on unavailable hosts the ordinary icon directly toggles the same setting. It
keeps application functionality rather than discarding essential actions. A
standalone application's pubspec must declare `natively` and `natively_widgets`.
No invented `PlatformCapabilities.of` or menu-specific capability service is used.

A declaration outside this advertised contract fails existing unsupported-request
validation (`UnsupportedError` before controller attachment/publication). Native
prevalidation rejects unavailable menu descriptors/commands before effects. This
is the existing policy for requests outside an admitted feature contract, not an
availability-only exception for an otherwise admitted runtime. An unattached
controller keeps existing semantics: `isOpen == false`, `open()` and
`closeChildren()` throw StateError; `close()` is harmless. Do not construct an
unavailable anchor and expect an inert menu or an ordinary-button fallback.

Ordinary buttons have **no nativeMenu argument or internal button configuration**.
Null onPressed disables the whole trigger. Enabled onPressed is an ordinary
callback: it may call controller.open(), close(), or decline opening. MenuAnchor
owns association with the same retained native button; there is no input overlay.
An item callback being null disables that row independently. Checked values remain
application state; selection calls the current callback once. Removed/disabled
rows and disabled/removed owners cannot invoke stale actions, even when native
visuals retain an earlier snapshot. Reopening uses current declarations.

Android uses official Compose Material3 1.5.0-beta02 Expressive popups from the
existing View anchor. Automatic AppBar overflow stays AppCompat and can differ
visually. UIKit17.4+ opens UIMenu directly on the actual UIButton through public
primary-action APIs, only when the ordinary callback requests it. UIKit automatic
More is a separate source: an application menu requested there retains its approved
edit-menu wrapper and an extra activation. Ordinary automatic overflow itself
remains unchanged on older framework runtimes; it does not admit MenuAnchor there.
Native components own drawing, placement/edge avoidance, motion, focus, interaction
and accessibility. Native snapshots may retain old labels/check decoration until
reopening. No continuous Dart replay is used.

Omitted explicit styling retains native defaults; clearing restores them. Existing
button appearances, contextual AppBar fitting, tonal/background ownership, glyph
contrast and passive live-avatar content are unchanged by association. Supported
row styles follow the [complete API classification](tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-surface.md)
under the accepted ADR; arbitrary Widget rows, Flutter overlays,
custom placement/focus policy and unsupported styles are not implied. Hierarchical
menus use native submenus; closeChildren is an attached flat no-op and throws
UnsupportedError for hierarchy. close() dismisses the complete native menu.

Controller observations are native and asynchronous. A request is not an opening.
R1/R2 allow fresh explicit requests while older native dismissals finish; matching
configuration identity protects each current controller. No retries or delays.
Android matched native keyboard evidence verifies Down/Tab focus, activation,
Back child return and Escape root dismissal; Left/Right did not navigate children
in either reference or Natively. The owner confirmed satisfactory manual UIKit keyboard and VoiceOver behavior
on 5 November. This is owner-confirmed acceptance, without invented per-case
observations or automated logs; earlier pending reports are historical.

Flutter API verified: the bounded MenuAnchor/MenuController and row surface,
including SubmenuButton, uses the retained complete audit. Flutter baseline:
3.47.2 / Dart3.13.2, framework d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations include native popup layout/appearance, asynchronous root
observations, admitted runtime boundaries, restricted declarations and child-only
control. The audit classifies omitted parameters; no full Flutter parity is claimed.

[Current availability evidence and older-iOS follow-up](tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/README.md).
Phase15 remains open. F1 is rejected, F2 unapproved and N1 pending/unimplemented.

## MenuItemButton styling — approved experimental subset

`MenuItemButton(style: ButtonStyle(...))` requires known menu capability **4 or 5**, even
for an empty or no-op-only style. Updated Dart and native hosts ship together.
Unstyled declarations still use descriptor2 on a known2 host and descriptor3 on
known3/4/5 hosts. CheckboxMenuButton and SubmenuButton gain no style parameter.
The [runnable application](tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/examples/main.dart)
shows AppBar/body icon/live-avatar anchors, checked/disabled items, a styled submenu
leaf and clearing the whole style with null.

| ButtonStyle input | Android Expressive | UIKit UIMenu/UIAction |
| --- | --- | --- |
| foregroundColor | Text color; image fallback | Image fallback only; native title color |
| backgroundColor | Native command-row container color | Intentional no-op |
| iconColor | Native image tint | Native image tint |
| textStyle | Font size/weight/style/family; inherits omitted native fields | Intentional no-op |
| padding | Native row content insets in logical dp, direction resolved | Intentional no-op |
| iconSize | Leading image slot size in dp | Intentional no-op |
| overlayColor; minimumSize/fixedSize/maximumSize; alignment/iconAlignment; side/shape; visualDensity; tapTargetSize; enableFeedback | Intentional contextual no-ops | Intentional contextual no-ops |

TextStyle.color is a no-op on both platforms. Valid shared values do not throw
because a native mapping is absent; invalid colors, sizes, insets and other admitted
values still fail validation before publication. No destructive semantics are
inferred from colors. There is no MenuItemButton.styleFrom or menu theme facade.
The [complete pinned-baseline audit](tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md)
classifies all constructor/member/styleFrom/ButtonStyle/state entries.

Resolution uses only `{}` for an enabled callback or `{WidgetState.disabled}` for
a null callback. Native components retain hover/focus/press feedback and control
all menu geometry. Image precedence is explicit leading Icon.color, style.iconColor,
style.foregroundColor, then native default. Null style fields or state resolutions
retain current native defaults. Replacing a style without an old property or
setting style:null clears it; ButtonStyle.copyWith(null) retains its field.
Native rows may retain an open snapshot. Reopening uses current styling, theme,
direction and callbacks; current disabled/membership checks still govern selection.

For example, this row remains disabled while requesting a reddish disabled color:

```dart
MenuItemButton(
  onPressed: null,
  style: ButtonStyle(
    foregroundColor: WidgetStateProperty.fromMap({
      WidgetState.disabled: const Color(0xFFEF9A9A),
      WidgetState.any: Colors.red,
    }),
  ),
  leadingIcon: const Icon.adaptive(
    material: Icons.person,
    sfSymbol: SFSymbols.person,
  ),
  child: const Text('Export'),
)
```

Android applies the current resolved foreground to both label and image fallback,
including disabled rows. UIKit accepts the image tint, including a reddish
disabled image, but keeps its own title color and disabled-title treatment.
`iconColor` changes only the image; explicit `leadingIcon: Icon(color: ...)` wins
over either state map. These requests never change whether an item is enabled.
See the [state-color application/native comparisons](tasks/ordinary_button_styling_2026-11-05/menu-state-colors/README.md)
for light/dark, enabled transitions, clearing and disabled-input evidence. UIKit
row titles are not custom rendered to bypass the public UIAction limitation.

The same leaves apply in body, leading, actions and native submenus. Automatic
AppBar overflow remains AppCompat/UIKit; styling applies to the application menu
opened by its callback, not the outer overflow row or More wrapper. Native platform
visual differences are intentional. The accepted fitting/background/contrast and
R1/R2 presentation owners are unchanged.

## Explicit destructive commands — Natively extension

Experimental `MenuItemButton(destructive: true, ...)` requires known menu
capability **5** and matched updated Dart/native hosts. Its `bool` default is
`false`. This is a **Natively-specific extension**, not a Flutter parameter.
It applies only to command leaves, including leaves in a SubmenuButton. It
never performs deletion, adds confirmation, infers intent from a title/color/icon,
or enables a null callback. Ordinary buttons have no menu or destructive field.

| | Native behavior |
| --- | --- |
| UIKit 17.4+ | Adds public UIAction `.destructive`, alongside `.disabled` when needed. UIKit owns destructive title color, image feedback and accessibility. Arbitrary title foreground remains unavailable. Existing explicit alwaysOriginal image tint remains supported. |
| Android API24+ | Official Expressive command row uses current `MaterialTheme.colorScheme.error` for enabled label/image fallback. Compose exposes no destructive action role: this is Natively's semantic-to-theme projection through public color slots. Disabled rows keep native disabled defaults unless explicitly styled. |

Explicit image precedence: `leadingIcon`'s `Icon.color`, resolved
`ButtonStyle.iconColor`, resolved `foregroundColor`, enabled destructive theme
fallback, native default. On Android resolved foreground also overrides the label
fallback, including disabled state. UIKit retains its native destructive/disabled
title presentation regardless of foregroundColor. Other styling admissions and
no-ops above are unchanged. No new role is invented for TalkBack.

Updating `destructive` to false restores ordinary native role/defaults on the
next opening. Independently supplied style remains until cleared; set `style:null`
and omit Icon.color to restore all native colors. An open native snapshot may
retain its earlier role/colors; current membership/enabled/callback checks still
protect selection. Theme colors resolve in the native presenter, not Dart.

[Complete runnable Delete example](tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/examples/main.dart)
includes enabled and disabled Delete items. [Approval, native comparisons and
validation](tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/README.md)
separate this extension from the pinned Flutter audit. Earlier descriptor2/3/4
hosts remain valid for their original requests; do not send destructive intent to
them. The existing measurement-context capability is the source of availability.
Initial iOS17.4+ availability, native snapshots and recorded accessibility/runtime
limitations remain. Phase15 is open; N1 remains pending and unimplemented.

## Commit-scope acceptance limits — 6 November 2026

The style, destructive-action and ordinary-button additions remain experimental.
Fresh native/application execution covers iOS26.4 and Android; earlier iOS27
evidence does not validate these additions. Fresh iOS27, physical accessibility
and hardware-keyboard verification for this scope remain outstanding. Earlier
owner-confirmed general menu observations are historical evidence, not per-case
passes for these additions. iOS16–17.3 menu execution is neither verified nor
admitted (capability0); applications must choose an essential-action alternative.
N1 remains pending/unimplemented and Phase15 remains open.

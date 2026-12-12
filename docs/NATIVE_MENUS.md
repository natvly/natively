# Native MenuAnchor menus (experimental)

Use `MenuAnchor.toolbar` for a menu opened from an AppBar button.
Use `MenuAnchor` with `MenuController` for application-controlled presentation.
The API is
experimental on Android API 24+ and iOS 17.4+. On iOS 16–17.3, the native
action-sheet fallback is limited to **flat, unstyled `MenuItemButton` actions**.
Focused tests cover the fallback mapping. Execution on iOS 16–17.3 remains
unverified.

## Declare a toolbar menu

Put `MenuAnchor.toolbar` in `AppBar.leading` or `AppBar.actions`. Supply
`builder` and `menuChildren`. `enabled` defaults to `true`. When it is `false`,
the builder receives a null `onPressed`. Pass the callback directly to the
button you return.

To migrate an earlier icon-only declaration, move `icon`, `tooltip`, `style`,
and `ios` into an `IconButton` returned by the builder. Keep the existing
`enabled` and `menuChildren` on `MenuAnchor.toolbar`.

```dart
MenuAnchor.toolbar(
  builder: (context, onPressed) {
    return IconButton(
      onPressed: onPressed,
      tooltip: 'Options',
      ios: const IOSBarItemStyle.standalone(),

      icon: const Icon.adaptive(
        material: Icons.more_horiz,
        sfSymbol: SFSymbols.ellipsis,
      ),
    );
  },

  menuChildren: [
    MenuItemButton(onPressed: archive, child: const Text('Archive')),
  ],
)
```

UIKit opens the actual icon item's menu on iOS AppBar button capability 4 or 5.
Android and admitted capability 3 iOS hosts open their existing native menu on
activation. Row selection invokes the current action on both platforms, including
through the platform's supported overflow path. The constructor provides its own
activation callback. The ordinary
`MenuAnchor` constructor keeps its existing behavior.

Return a title-only `TextButton` to show a text trigger. On iOS 17.4 and later,
this uses the direct system item on hosts with AppBar button capability 5.
Android also supports `TextButton.icon`, `FilledButton` and its tonal variants,
`OutlinedButton`, and `ElevatedButton` through their existing button profiles.
On iOS, choose an `IconButton` or a plain title-only `TextButton` for this
constructor. Configured label variants and label-plus-icon triggers are
unavailable on that platform's declarative toolbar path.

```dart
MenuAnchor.toolbar(
  builder: (context, onPressed) => TextButton(
    onPressed: onPressed,
    child: const Text('Options'),
  ),
  menuChildren: [
    MenuItemButton(onPressed: archive, child: const Text('Archive')),
  ],
)
```

## Availability and row declarations

Use `MenuAnchor.isSupported(context)` before constructing an anchor when an
application needs an unavailable-host alternative. This experimental **Natively
extension**, absent from Flutter, reads the nearest root's host snapshot through
the same predicate as declaration validation. Base support is Android or
iOS17.4+ with known menu capability2–5, or iOS16–17.3 with matched capability6.
Missing/unconfigured roots, unknown capabilities and other combinations return
false. It creates no controller or view; an OS number alone never upgrades a host.

True guarantees an admitted flat unstyled text-action declaration, not every
menu shape. Capabilities3–5 admit body anchors/hierarchy,4–5 styled rows,5
explicit destructive actions. Capability6 is a distinct compatibility branch,
not a superset of5: it admits body/AppBar flat text actions, disabled/null
callbacks and destructive roles through descriptors3/5. Checked state, icons,
submenus, nonnull row styles and preferred element sizes reject before effects;
they are never flattened or discarded. Existing AppBar button hosting and body
trigger composition requirements remain independent. Unknown versions are not
forward-compatible guesses.

On iOS 17.4+ with AppBar button capability 4, an AppBar `IconButton` carries
`UIBarButtonItem.menu`. UIKit presents the authored rows from the actual
toolbar item, including leading symbols, checked and disabled states,
destructive roles, and native submenus. Passive composed trigger artwork
becomes the item's image. Capability 3 hosts retain the controller-driven
mapping. Body and Android icon triggers retain their existing mappings.
See the [availability example](../examples/counter/lib/native_menu_availability_main.dart)
and [current capability
query](tasks/native_menu_capability_query_2026-11-08/README.md) and
[action-sheet contract/evidence](tasks/native_menu_capability_query_2026-11-08/FALLBACK_DECISION.md).

A declaration outside this advertised contract fails existing unsupported-request
validation (`UnsupportedError` before controller attachment/publication). Native
prevalidation rejects unavailable menu descriptors/commands before effects. This
is the existing policy for requests outside an admitted feature contract, not an
availability-only exception for an otherwise admitted runtime. An unattached
controller keeps existing semantics: `isOpen == false`, `open()` and
`closeChildren()` throw StateError; `close()` is harmless. Do not construct an
unavailable anchor and expect an inert menu or an ordinary-button fallback.

Ordinary buttons have **no nativeMenu argument or internal button configuration**.
Null `onPressed` disables the whole trigger. On controller-driven triggers,
`onPressed` can call `controller.open()`, `close()`, or decline opening.
On direct iOS system toolbar menus a nonnull `onPressed` enables the
item. UIKit opens the menu without invoking it. Change the enabled
declaration ahead of time to gate native activation.
An item callback being null disables that row independently. Checked values remain
application state; selection calls the current callback once. Removed/disabled
rows and disabled/removed owners cannot invoke stale actions, even when native
visuals retain an earlier snapshot. Reopening uses current declarations.

Android uses official Compose Material3 1.5.0-beta02 Expressive popups from the
existing View anchor. Automatic AppBar overflow stays AppCompat and can differ
visually. On iOS 17.4+, configured UIButton triggers use the public
primary-action APIs. A direct system item uses UIKit's own toolbar menu and
overflow presentation. UIKit can expose its titled menu inside More. An overflowed configured UIButton
keeps the existing edit-menu wrapper and its extra activation. Ordinary automatic overflow itself
remains unchanged. The older-runtime action-sheet path requires the actual
retained button or system bar item as its popover source. Rebuild an older
app host to enable the system item mapping.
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
UnsupportedError for hierarchy. `close()` dismisses the complete menu on
controller-driven triggers.

A direct iOS system toolbar menu has no public UIKit root presentation
observation or programmatic control. Its `isOpen` stays false,
`onOpen` and `onClose` receive no events, and calling `open()` or `close()`
on the attached controller throws an actionable `UnsupportedError`. Use
`TextButton.icon` or a supported body trigger for callback authorization,
external control or lifecycle observations. R1/R2 continue to govern
configured UIButton dismissals.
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

## iOS16–17.3 flat-action fallback — approved 8 November amendment

This amendment supersedes the older initial-availability statements above and in
historical task records. Capability6 uses the existing menu owner and descriptors,
without a constructor, mutation opcode, event, timer, queue, retry or transport.
The ordinary button callback retains authority to request or decline opening.
UIKit presents the UIAlertController action sheet; on popover presentation the
actual retained button/current bounds supply sourceView/sourceRect. UIKit owns
appearance, edge avoidance, accessibility, cancellation and dismissal.

`isOpen`/onOpen observe successful native presentation, not the open request.
Native selection uses current configuration/token/row authority. Removed or
disabled rows cannot call stale callbacks. Cancel, adaptive dismissal,
programmatic close, disabled/removed triggers and route retirement use the same
presentation owner. UIKit completion/delegate callbacks finish observation;
there is no presentation-state replay. Submenus/checked state are rejected,
not approximated. The native Cancel action is system-owned; popover presentation
may instead use outside dismissal.

Independent public UIKit lifecycle probe on iOS27 verifies presentation completion,
selection and adaptive outside cancellation. Focused descriptor/lifecycle tests
pass. This proves the chosen public callback ordering on that runtime; it does
not verify appearance or execution on iOS16–17.3. An existing approved/free older
target is required before that acceptance can be claimed. Newer iOS UIMenu and
Android mappings remain unchanged. This is an explicit native presentation
substitution, not Flutter overlay or UIMenu appearance parity.

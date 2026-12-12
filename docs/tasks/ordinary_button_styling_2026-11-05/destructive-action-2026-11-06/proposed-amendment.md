# Proposed ADR-0047 amendment — explicit destructive menu actions

Status: **DSTR1–DSTR3 APPROVED; implemented and scoped validation complete** (6 November 2026).
The owner replied **“Approve DSTR1–DSTR3”** to
`call_3856d35af89642df9560c5a5d2778548` in this chat. This approves the bounded
API, mapping and protocol below, not full acceptance or Phase 15 completion.
S1–S3 and C1 remain accepted. N1 stays pending and unimplemented.

## DSTR1 — one explicit cross-platform semantic extension

Add `this.destructive = false` and `final bool destructive;` to the existing
MenuItemButton constructor/class. Its complete proposed constructor is:

```dart
const MenuItemButton({
  super.key,
  this.onPressed,
  this.style,
  this.destructive = false,
  this.leadingIcon,
  this.closeOnActivate = true,
  this.child,
});
```

`destructive` is explicitly **Natively-specific**, not Flutter-compatible API.
Pinned Flutter 3.47.2 MenuItemButton's complete 17-entry constructor has no role or
destructive property. Reuse the full [accepted S1 audit](../../app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md) for the existing entries and public
methods/properties; no other entries are reclassified. No generic ButtonRole enum,
IOSButtonStyle field, ordinary-button property, checkbox/branch role, confirmation,
action inference or callback change. A command leaf inside SubmenuButton supports
this same property. Intent comes solely from the boolean, never label/icon/color.

Omitted/false is the existing ordinary row. Updating true to false restores ordinary
native appearance on the next opening; an already-open menu may retain its native
snapshot. Null onPressed remains disabled regardless of this flag or styling.
There is no styled appearance claim for the enclosing AppCompat overflow wrapper.

## DSTR2 — native mapping and explicit-style precedence

| | Mapping | Explicit style and disabled state |
| --- | --- | --- |
| UIKit 17.4+ | Existing UIAction `attributes` union of `.destructive` when true and `.disabled` when callback is null. Existing native UIAction/UIMenu presenter remains. | UIKit owns destructive title appearance, disabled presentation and accessibility. Arbitrary foregroundColor still cannot color titles. Existing final explicit image tint uses the same public alwaysOriginal UIImage path; UIKit owns its final state feedback. No title-color API/private row view. |
| Android 24+ | Existing official Material3 1.5.0-beta02 Expressive DropdownMenuItem; enabled destructive text/leading icon fallback uses **current MaterialTheme.colorScheme.error**, through public MenuItemColors.copy and native Icon tint. | This is Natively's semantic-to-theme mapping, **not a native destructive role exposed by Compose**. Current explicit foreground overrides label fallback. Image precedence remains Icon.color > resolved style.iconColor > resolved foregroundColor > destructive error fallback > native default. Disabled destructive items retain native disabled text/icon defaults unless the existing current-state explicit color projection supplies a value. No hardcoded red, change to disabled opacity, custom shape/background or additional accessibility role. |

Both platforms preserve existing background/font/padding/iconSize projections and
intentional UIKit no-ops. Native drawing, focus, dismissal, animation, positioning,
selection, rapid reopening and callback validation remain unchanged. Theme values
resolve inside the existing native composition, not copied to Dart/wire. Native
snapshots can retain old roles/colors while selection always uses current authority.

Public sources checked:
- Pinned Flutter `menu_anchor.dart` lines927–951 and S1 complete API audit.
- Pinned official source jar SHA256
  `124c8c15190772daf273007dbf54524ef4f66e0a4afa9f3c6a25190ca13d0387`,
  commonMain/androidx/compose/material3/Menu.kt, shape-taking DropdownMenuItem
  lines386ff: no destructive/role parameter; it assigns native `Role.Button`.
- [Official artifact source](https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3-android/1.5.0-beta02/material3-android-1.5.0-beta02-sources.jar),
  [MenuItemColors](https://developer.android.com/reference/kotlin/androidx/compose/material3/MenuItemColors),
  [Material ColorScheme.error](https://developer.android.com/reference/kotlin/androidx/compose/material3/ColorScheme)
- [Apple destructive attribute](https://developer.apple.com/documentation/uikit/uimenuelement/attributes/destructive),
  installed public UIKit UIAction.h/UIMenuElement.h. This attribute permits native
  prominent/destructive styling; it does not promise arbitrary developer text colors.

Independent native comparisons are required before claiming implementation/visual
acceptance. None of the above is an application-level destructive support pass.

## DSTR3 — bounded descriptor/capability change

Capability **5** includes accepted capability4. UIKit advertises5 only on17.4+,
zero below; Android on existing admitted hosts. No C ABI, mutation, event, request,
controller or measurement-shape change. Update exact-known-value/context checks.
Matched experimental Dart/native hosts must update together, as with S2.

New hosts retain descriptor2/3/4 acceptance unchanged. New Dart emits descriptor5
only if some command leaf has destructive:true; otherwise unchanged 2/3/4 rules.
Every recursive descriptor5 row has the descriptor4 exact keys plus required
`"destructive": false|true`. Command leaves may be true; checked rows/submenu branches
must be false. `style` stays nullable with its existing schema. New Dart requires
capability5 for any true flag before publishing; no silent fallback or action loss.
Clearing the final destructive flag can return to descriptor3/4. Descriptor version
changes do not change row token, native button identity or owner authority.

Existing abstractions inspected:
- MenuItemButton / _MenuAnchorElement._descriptor / _row / _select / _resolveMenuStyle
  in packages/natively_widgets/lib/src/native_menu.dart.
- NativelyNativeMenu.MenuRows and existing native parsers/model.
- NativelyIosHost+Validation UIAction construction, direct native presenter lifecycle.
- Existing capability/measurement-context forwarding and strict descriptor tests.
Reason a new abstraction is necessary: none; extend those existing owners only.

Ownership analysis:
- Dart owns destructive intent, style input, current callbacks/membership/enabled.
- Natively owns validation/association, version negotiation and semantic projection.
- Native platform owns rendered style/defaults, feedback, focus, access, presentation.
Platform requirement being satisfied: UIKit exposes an action attribute; Compose
exposes native theme color slots but no destructive action role.
Why existing ownership is insufficient: no ownership change is needed; current
wire lacks explicit intent and cannot infer it from existing style values.

## Approved copyable example

```dart
import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: DeleteExample()));

class DeleteExample extends StatefulWidget {
  const DeleteExample({super.key});

  @override
  State<DeleteExample> createState() => _DeleteExampleState();
}

class _DeleteExampleState extends State<DeleteExample> {
  int selections = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Delete selections: $selections'),
      actions: [
        MenuAnchor(
          menuChildren: [
            MenuItemButton(
              destructive: true,
              onPressed: () => setState(() => selections++),
              leadingIcon: const Icon.adaptive(
                material: Icons.delete,
                sfSymbol: SFSymbols.trash,
              ),
              child: const Text('Delete'),
            ),
            const MenuItemButton(
              destructive: true,
              onPressed: null,
              leadingIcon: Icon.adaptive(
                material: Icons.delete,
                sfSymbol: SFSymbols.trash,
              ),
              child: Text('Delete unavailable'),
            ),
          ],
          builder: (context, controller, child) => IconButton(
            tooltip: 'Item actions',
            onPressed: controller.open,
            icon: const Icon.adaptive(
              material: Icons.more_vert,
              sfSymbol: SFSymbols.ellipsis,
            ),
          ),
        ),
      ],
    ),
    body: const Text('The example only counts selections; no deletion is performed.'),
  );
}
```

## Acceptance after approval

Test omitted/true/false clearing on retained root/submenu declarations, version
negotiation and strict parser rejects, disabled/stale selection and callback
replacement once. Verify current style precedence/null resolution, light/dark
native theme changes, disabled defaults, explicit icon/foreground override.
Use independent UIKit and official Compose controls and actual application input
on approved available targets; inspect labels/icons before/after update/reopening.
Recheck shared ordinary-button regressions, transport parity, capability context
and API docs. Reuse unchanged fitting/overlap/menu authority evidence. Physical
VoiceOver/hardware-keyboard/new-runtime execution are not authorized by this proposal.
Phase15 remains open. Approval is specifically DSTR1–DSTR3; no other public API,
style admission, lifecycle mapping or dependency is proposed.

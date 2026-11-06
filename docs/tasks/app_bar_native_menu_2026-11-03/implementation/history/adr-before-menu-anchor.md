# Historical superseded record

Not the current API. Ordinary-button nativeMenu was rejected and removed. See current ADR-0047 and MenuAnchor examples.

# ADR-0047: Application-defined native menus on AppBar buttons

**Status: Accepted for implementation — 2026-11-03 owner approval; admission pending acceptance.**

Date: 2026-11-03. Inspected branch `phase/15-theme-adaptive-design`, HEAD
`180ecfdb1b93c4b8e4f9482cf88cb81a053ea240`. No branch switch. This proposal
does not admit an API, complete an acceptance gate, or close Phase 15.

## Approved bounded decision

The owner approved the API, native ownership, snapshot semantics and additive property/event/
capability contract below for implementation and validation as one experimental
slice. This amends ADR-0006's capability mapping, ADR-0037's configured-button
activation, ADR-0038's icon-resource use and ADR-0045's one-primary-action overflow
projection **only for buttons explicitly configured with `nativeMenu`**.

Automatic overflow remains platform-owned. Existing ordinary buttons, subtree
hosting, fitting, search, navigation and progress retain their accepted contracts.
No new widget renderer, popup route, gesture recognizer, layout primitive, native
view type, mutation opcode, scheduling owner or navigation mechanism. The bounded Android Compose dependency exception below is approved.
Approval permits work; admission still requires the gates in the
[task specification](../../README.md).

## Existing abstractions inspected

| Existing owner | Extension |
| --- | --- |
| `TextButton` library, `_ButtonInputs`, `_ConfiguredButtonElement`; all four `IconButton` constructors; generic `Button` | Attach immutable menu configuration to the current native control; preserve keys, mounted content, compatible State, focus/controller ownership and whole-button fitting. |
| `IconData`, `SFSymbol`, `IconResource`, existing font selector/directional symbol resolution and native glyph/image resolvers | Reuse resource identities and availability validation. No menu-specific icon catalogue or Icon widget subtree. |
| `NativeControlRootElement.dispatchEvent`, `NavigationActivity`, current callback registry | Deliver a menu selection to the latest owner/configuration through the existing event path and route-activity gate. |
| Android `PlatformNode.NativeItem`, AppBar `MenuItem`/actionView/leading control, `NativelyAppBar` popup theme, teardown | Build native menu rows and overflow submenus from one descriptor. Open via the actual native control's click listener. |
| UIKit `UIBarButtonItem`, configured `UIButton`, subtree slot, `UIBarButtonItemGroup.menuRepresentation`, dispatch and teardown | Set native menus on the existing button/item and reuse semantic overflow groups. |
| Shared native-model property values; FFI optional capability lookup/context; production and Dev mutation/event codecs | One transport-neutral descriptor and event. Both transports carry identical semantics. |

Reason a new abstraction is necessary: there is no application-defined public menu
configuration/model in the repository. The existing overflow implementation owns
native presentation and guarded activation but derives rows from AppBar children;
it cannot represent application rows, their identities or callbacks. Two small
immutable configuration classes and one platform-specific enum are needed. They
are data, not a second presentation/lifecycle system.

## Public contract proposed

All names below are **Natively-specific extensions**, not Flutter APIs. The
[complete pinned API audit](../../api-audit.md)
precedes this surface. No `PopupMenuButton`, `MenuAnchor`, `MenuController`,
`MenuItemButton`, `PopupMenuItem` or `showMenu` facade is admitted.

```dart
enum IOSNativeMenuElementSize { small, medium, large }

class NativeMenu {
  const NativeMenu({
    required this.items,
    this.enabled = true,
    this.iosPreferredElementSize,
  });

  final List<NativeMenuItem> items;
  final bool enabled;
  final IOSNativeMenuElementSize? iosPreferredElementSize;
}

class NativeMenuItem {
  const NativeMenuItem({
    required this.id,
    required this.label,
    this.materialIcon,
    this.sfSymbol,
    this.iconColor,
    this.enabled = true,
    this.checked,
    this.onSelected,
  });

  final String id;
  final String label;
  final IconData? materialIcon;
  final SFSymbol? sfSymbol;
  final Color? iconColor;
  final bool enabled;
  final bool? checked;
  final VoidCallback? onSelected;
}
```

Add nullable `NativeMenu? nativeMenu` to `IconButton`, `.filled`, `.filledTonal`,
`.outlined`, `TextButton`, `TextButton.icon`, and existing Natively `Button`.
Admit it only when the existing control is hosted as AppBar leading/action.
Standalone menu buttons and independent controls nested inside passive content
remain deferred to ordinary native-control menu hosting. No AppBar parameter.

Rules:

- `onPressed` remains required nullable. While `nativeMenu != null`, it must be
  null; `onLongPress` must also be null. The native menu is the primary action.
  Reject ambiguous callback combinations before publication. Other buttons keep
  their current callback semantics. No synthetic pressed callback opens the menu.
- Menu trigger enabled = `nativeMenu.enabled && items.isNotEmpty`; this overrides
  the ordinary null-onPressed disabled rule only in menu mode. A menu whose rows
  are all disabled may still open. Native disabled/controller/focus state must
  reflect the effective trigger state. Clearing `nativeMenu` restores ordinary
  button semantics, including any newly supplied `onPressed`.
- A row is enabled only when both `enabled` and `onSelected != null`. Selection
  invokes the latest callback once, after current-owner/membership/enabled checks.
  `checked == null` is noncheckable; false/true are native unchecked/checked.
  Application State owns changes; selecting never automatically toggles a row.
  `IconButton.isSelected` and `selectedIcon` remain independent trigger state.
- IDs and labels must be nonempty; IDs must be unique within one menu. Duplicate
  labels are allowed. IDs express continuous membership across reorder/updates;
  removal followed by re-addition is a new membership even with the same ID.
  Configuration lists are immutable caller inputs, copied to a resolved snapshot
  before validation/publication. Changing a list in place is not an update API.
- Rows are flat, ordered, native text actions. No arbitrary widgets, nested
  application submenus, dividers, mixed state, automatic radio grouping, shortcut
  registration, programmatic open/close, onOpen/onClose or cancellation callback.
  The overflow container can add its own native parent submenu.
- `materialIcon` is an existing bundled glyph for Android; `sfSymbol` is an
  existing explicit symbol for UIKit. Each is optional and applies only to its
  platform. No resource substitution or Material-to-SF-name inference. Resolve
  direction using the existing AppBar environment and existing resource rules.
  Missing/unavailable *requested* resources fail clearly as resource errors;
  examples use symbols present at the iOS 16 floor. No new `Icon` projection API.
- Menu icons are decorative; row label is its accessible name. Native row metrics
  own icon placement/extent and text sizing, including large text and RTL.
  Reuse the existing glyph drawable/SF image machinery; no custom row drawing.
- `iconColor` explicitly tints that row's native image/drawable. Omitted/cleared
  tint reconstructs the untinted native resource and native default treatment.
  It has no effect on a platform for which that row has no icon. Native disabled
  appearance may modify explicit tint. Do not recolor text or synthesize selection
  backgrounds. ButtonStyle continues to style the trigger, not menu rows.
- `iosPreferredElementSize` maps to `UIMenu.preferredElementSize` on iOS 16+.
  Omitted/cleared means a freshly constructed UIMenu's default, not a Natively
  hardcoded `.large`. It is an intentional no-op on Android; actions remain fully
  functional. UIKit may choose a native arrangement for the preference.
  On UIKit, explicit `small` requires an SF Symbol on every row because UIKit can
  present icons without visible labels; labels remain required for accessibility. The
  developer must choose recognizable symbols. No forced row count or layout.

Concrete [icon and avatar examples](../../proposed-api.md)
include application-controlled selection and disabled items. They are proposed
source, not compile/runtime evidence before implementation.

## Native presentation and runtime mapping

| Path | Mapping and availability |
| --- | --- |
| Android API 24+ visible action or explicit leading control | Official Compose Material3 1.5.0-beta02 Expressive DropdownMenuPopup/DropdownMenuGroup and expressive item overloads, anchored to the retained native View through the official position provider. The AppBar owns one passive ComposeView; native click opens it. Compose owns popup geometry, motion, focus and dismissal. See the approved amendment below. |
| Android automatic overflow | The same resolved rows populate `Menu.addSubMenu` under the trigger's current semantic label/icon/check state. Native overflow and submenu presentation expose every action; no single fake onPressed row. Existing nonmenu actions unchanged. |
| UIKit iOS 16+ system bar item | `UIBarButtonItem.menu`, with native `UIMenu`/`UIAction` title/image/attributes/state. No target/action for a competing primary action. |
| UIKit iOS 16+ configured or composed control | Existing `UIButton.menu` and `showsMenuAsPrimaryAction = true`. Keep native control and hosted passive content. Do not install an overlay interaction or intercept native context-menu gestures. |
| UIKit native More overflow | Extend the existing group `menuRepresentation` projection: ordinary actions remain UIAction; a menu trigger becomes a labeled UIMenu with the same guarded child UIActions. Preserve grouping/search rules and essential actions. |
| iOS 16–25 / Android API 24–35 | Same essential native menu APIs; no iOS 26 menu dependency or custom older-OS renderer. Existing button appearance fallbacks remain in force. UIKit preferred element size exists from 16; Android's no-op is explicit. Actual execution evidence is a separate admission gate. |

Both platforms own drawing, highlight/check appearance, motion, dismissal, pointer/
keyboard/accessibility activation, native traversal and focus restoration. Native
Enter/Space/D-pad/escape/back/outside interaction is tested independently; no Dart
focus loop or OS-visual parity promise. Existing native accessible trigger name is
required: nonempty IconButton.tooltip (also for avatars), or projected button label.
Native menu row labels/disabled/check state must be exposed to accessibility.

### Official design guidance versus available components

Read 2026-11-03: [Apple menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus)
(including its published Markdown), [Material menus overview](https://m3.material.io/components/menus/overview),
[guidelines](https://m3.material.io/components/menus/guidelines) and
[accessibility](https://m3.material.io/components/menus/accessibility). These guide
the choices below; they do not establish API availability or runtime acceptance.

| Design guidance | Concrete mapping / bounded limitation |
| --- | --- |
| Clear short action labels, meaningful icons and recognizable trigger | Required row labels; native title/image and existing trigger tooltip/label. Application chooses wording/order. No inferred actions or icon substitutions. |
| Show unavailable commands as disabled; Apple permits opening all-disabled menus | Publish disabled native rows. Nonempty menu remains openable even with no enabled rows. Disabled selection never invokes a callback. |
| Show current settings with selection indicators | `checked` projects to UIKit UIAction.state and Android MenuItem checkability/checked state. Application controls it. Native command selection closes the menu; this is not Material's persistent multi-select interaction. No check-shape/color reproduction. |
| Native placement, edge avoidance, sizing, scrolling, motion and dismissal | UIKit menu presentation / Compose Expressive popup and AppCompat overflow SubMenu own them. No hardcoded menu width, target size, edge offsets, animation, scrollbar or Dart layout. Test against independent references. |
| Apple's small/medium arrangements for suitable related actions | Public UIKit preferredElementSize only. Small requires supplied SF symbols; UIKit chooses arrangement and visible labeling. Android no-op. Omitted/cleared restores the native preference. |
| Material Expressive vertical-menu shapes, selection, motion and layouts | Android Views do not supply the new variant. The approved Compose Material3 beta02 implementation supplies it for visible triggers. AppCompat overflow remains native and can differ. No custom shape/motion or latched trigger state. |
| Keyboard and assistive-technology traversal, activation and disabled-state discovery | Keep the native control/menu accessibility tree and handlers. Material's suggested arrow opening, letter navigation and focusable disabled rows are design guidance, not a guarantee of every AppCompat/UIKit input mode. Record actual native-reference behavior for each tested input, including disabled-row discoverability and focus return. No emulated traversal or shortcut engine. |
| Grouping, nested application menus and richer menu content | Deferred; native APIs exist, but no such public configuration is admitted in this flat slice. Automatic overflow may supply a native parent submenu. No custom row content. |

Explicit `iconColor` and UIKit element-size preference use public native APIs.
Neither applies a complete Material visual profile or overrides native disabled,
selection or accessibility treatment. Everything else omitted retains native
defaults. Appearance acceptance means matching the independent component on that
platform/runtime/theme, not matching the other OS or every newer design drawing.

Public API/source evidence inspected 2026-11-03:

- [MDC 1.14.0 menu guidance](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Menu.md)
  uses AppCompat popup menus. The bundled Expressive theme supplies native styles.
- [AppCompat PopupMenu](https://developer.android.com/reference/androidx/appcompat/widget/PopupMenu),
  [Menu.addSubMenu](https://developer.android.com/reference/android/view/Menu#addSubMenu(int,int,int,java.lang.CharSequence)),
  [Toolbar](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar).
  Only public APIs; no MenuBuilder reflection/optional-icon hacks.
- [UIButton.menu](https://developer.apple.com/documentation/uikit/uibutton/menu),
  [showsMenuAsPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/showsmenuasprimaryaction),
  [UIBarButtonItem.menu](https://developer.apple.com/documentation/uikit/uibarbuttonitem/menu),
  [UIMenu.preferredElementSize](https://developer.apple.com/documentation/uikit/uimenu/preferredelementsize).
  Apple's published availability inspected directly: button menus/primary-action
  support from 14; element-size preference from 16.

AppCompat's public source clarifies why a custom actionView must not rely on
Toolbar's internal action-button anchor lookup. Visible buttons use public
Compose Expressive popup; overflow uses native AppCompat SubMenu. Both consume one descriptor/projection;
there is no alternate Dart menu renderer or duplicate callback/lifecycle owner.
References/probes will verify this integration, rather than calling private
ActionMenuPresenter APIs. No unresolved platform question requires a disposable
pre-approval probe: no live-row-refresh or force-dismiss animation promise is made.

## Ownership, updates and snapshots

Ownership analysis:

- Dart owns: immutable requested rows, continuous membership IDs, checked values,
  application State and the latest callback map.
- Natively owns: validation, transport-neutral resource descriptors, native owner/
  row association, current-action guards and release of native references/listeners.
- Native platform owns: open presentation, positioning, snapshots, interaction,
  selection feedback, keyboard/accessibility behavior and dismissal lifecycle.

Platform requirement being satisfied: native menu APIs retain actions/views that
can outlive a declarative update. A retained row must not activate an obsolete
application action. Why existing ownership is insufficient: existing overflow
guards address button node membership; application rows have no native node or
registered callback of their own. Add row membership within the existing button
owner, not another presentation state machine.

Use a nonzero, monotonic token in 1..0x7fffffffffffffff scoped to the existing button
Element (Dart signed-int range, encoded u64). Preserve
it while an application ID stays present; removal/clearing consumes that membership,
and re-addition gets a fresh token. No reuse or wrap. Native actions capture owner
ID + token and a weak reference to the existing native owner, never a Dart closure.
Require that exact owner still belongs to the current registry, so host reset or
node-ID reuse cannot redirect an old native action to a new owner. At native
selection, re-resolve current owner,
menu mode, effective enabled state and token/row enabled state; then dispatch.
Dart repeats current membership/enabled/callback and route-activity checks. A
callback-only update need not change the native descriptor; delivery always reads
the latest widget. No queue, epoch, acknowledgement or native-to-Dart row replay.

Every accepted update replaces the closed-menu configuration. **An already-open
native menu may retain its opening snapshot on either platform**: label, order,
icon, tint, enabled/check decoration and element-size preference need not refresh
until native dismissal and reopening. Reopening uses current configuration.
Native code may refresh naturally; applications must not depend on that refresh.
Stale disabled/removed rows remain inert even if native pixels look enabled.
Removed-then-readded IDs cannot invoke replacement actions through old snapshots.

Disabling/emptying/clearing the menu, hiding its owner for search, removing the
button/AppBar/route, or native-host reset invalidates actions immediately at the
current native boundary. Request dismissal with public APIs where the presenter
is available (Compose popup dismissal request, native toolbar menu close/dismiss, UIKit button
contextMenuInteraction dismissal); remove menu references/listeners with normal
owner teardown. Native transient dismissal timing remains platform-owned. A
retained platform snapshot must never resurrect actions or retain Dart callbacks.
No forced re-presentation on updates. Repeated opening must not stack Natively
presenters or accumulate listeners. Validate orphan dismissal/focus with actual
input; if public lifecycle cannot satisfy it, stop and amend this proposal.

Keep the existing native UIButton/MaterialButton and composed subtree roots across
compatible updates. Android's MenuItem wrapper is already replaced on parent/order
changes. Permit the same bounded wrapper replacement when switching plain item
to/from SubMenu: public MenuItem cannot mutate its submenu kind. Preserve logical
node ID, native hosted control/content and State; do not promise MenuItem wrapper
identity for this representation change. UIKit rebuilds immutable menu/action
objects while retaining the button/bar item. Menu rows are not widget Elements.

## Exact additive boundary contract

ABI-v8 mutation header/opcodes and all existing NATM/NATR records stay unchanged.
One STRING property `nativeMenu` on existing configured button/item types; absence
means no menu. The string is a versioned JSON object produced before transport
selection. JSON numbers are integers where specified; no NaN/infinity/coercion.

```json
{
  "version": 1,
  "enabled": true,
  "iosPreferredElementSize": null,
  "items": [{
    "token": "0000000000000001",
    "label": "Available",
    "enabled": true,
    "checked": true,
    "icon": {"kind": "symbol", "name": "checkmark"},
    "iconColor": null
  }]
}
```

- Exact keys shown; reject unknown/missing keys, wrong types, duplicate/zero tokens,
  unsupported versions and invalid resource/tint values before mutating the host.
- `enabled` is effective trigger enabled, `items` preserves order, `token` is
  exactly 16 lowercase hex digits for u64 in 1..0x7fffffffffffffff. Application
  IDs/callbacks are not sent.
- `iosPreferredElementSize`: null or integer 1 small / 2 medium / 3 large.
- `checked`: null, false, true. Row `enabled` already combines callback presence.
- `icon`: null, symbol object shown, or exact glyph object
  `{"kind":"glyph","selector":"<existing font selector>","codePoint":57846,"mirror":false}`.
  Resource resolution follows the current platform/environment before choosing
  FFI/Dev; hosts admit only their existing resource kind. Existing resource
  resolvers validate selector/scalar/symbol. Native menu image metrics apply.
- `iconColor`: null or integer ARGB32 in 0..4294967295. Reuse existing Color
  encoding and native image/drawable tint; null removes a prior tint.
- Validate complete JSON/native resources in existing batch preparation before
  publication. String/payload bounds remain the existing transport bounds.

One registered event `nativeMenuSelect` on the owner (no onPressed in menu mode),
payload exactly 8 little-endian bytes containing the nonzero u64 membership token.
Malformed payloads fail protocol validation; valid stale tokens are ignored.
Extend existing event-name/type validation and the route user-action gate. This
must work through shared event codecs and production FFI; no executable Live Dev
consumer is asserted where one does not exist.

Negotiate optional `natively_ios_app_bar_menu_abi_version` /
`natively_android_app_bar_menu_abi_version`, exact value 1. Missing/other version
means capability 0 and cannot admit this requested feature. Add `appBarMenuVersion`
to the existing configured-control host context through its current out-of-band
capability propagation/equality (not a new NATM field/version). Publish only after
capability validation; legacy hosts still run applications without menus. A missing
host implementation is distinct from OS availability. No essential action is
silently omitted and no supported older OS is rejected for lacking iOS 26 APIs.

## Implementation and acceptance boundary

The exact file/owner inventory, required first tests, independent references,
protected work, reproduction and readiness ledger are in the
[task specification](../../README.md).
The bounded approval includes those changes only. Any need for a renderer,
interaction emulation, new measurement shape, gesture interception, custom focus
coordination, standalone menu capability, or stronger snapshot synchronization
requires a further proposal before implementation.

Deferred: standalone hosting; nested application menus/groups/dividers; shortcuts;
controllers and lifecycle callbacks; broad menu styling/native typography APIs.
Not admitted: Flutter popup-route/overlay ownership, arbitrary row widgets/custom
drawing, Flutter ink/shadows/animation parity, exact cross-platform visuals or
mandatory live mutation of native snapshots. Phase 15 remains open.

## Owner-approved Compose amendment — 2026-11-03

The owner explicitly approved the scoped adoption in
[the assessment amendment](../../../app_bar_native_menu_compose_assessment_2026-11-03/proposed-adr-amendment.md),
including this ADR's complete public/wire/capability slice, official Material3
**1.5.0-beta02** (resolved Compose 1.12.0), compile SDK **37**, compatible Compose
compiler configuration, generated source/dependency registration, and the narrow
Counter Android Gradle changes required by its direct shared-host source set.
This supersedes the assessment's historical “not authorized”/Counter blocker and
this ADR's original visible AppCompat baseline. No Counter Dart/UI or Xcode edit
is authorized. AppCompat automatic overflow and UIKit mapping are retained.

The amendment's minimum hosting, ownership, runtime, defaults and acceptance
contracts are incorporated here: at most one lazy passive composition per existing
AppBar; existing View-tree lifecycle/saved-state owners; explicit disposal on
AppBar removal/reset; current native View anchor rectangle adapted to Google's
position provider; no replacement button or structural Compose layout. Native
foundation scrolling handles long popup contents. MaterialExpressiveTheme uses
expressiveLightColorScheme/darkColorScheme from current native brightness; other
native defaults remain omitted. Checkable rows use the public trailing-content
slot for a decorative native-resource checkmark. Omitted/cleared icon tint restores
native LocalContentColor. The beta dependency remains Android-host-only.

Use AGP 9.1.1's built-in Kotlin, Kotlin/Compose compiler plugin 2.4.0, JDK17 and
Gradle9.3.1; retain minSdk24/targetSdk36. No NATM/NATR framing, runtime substrate,
layout ownership or further public API change is approved. Native menu semantics,
including any snapshot until reopening, remain authoritative. Material design
guidance is distinguished from the component's verified interaction availability.
The retained assessment is historical probe evidence, including its 831,146-byte
APK delta; actual integration costs and acceptance must be recorded separately.
Phase15 remains open.

## Owner-approved MenuAnchor amendment — 2026-11-04

The owner explicitly approved **D1–D4** in [the exact bounded amendment](../../api-compatibility-review-2026-11-04/menu-anchor-adr-proposal.md). Approval provenance: the user attachment `ed107c61-65c0-4cbd-a038-ff236b72f780/Pasted text.txt`, beginning “Approve D1–D4 in the current ADR-0047 MenuAnchor amendment and implement the complete bounded MenuAnchor/MenuController slice on Android and iOS.” This is owner approval, rather than inference from this ADR.

That amendment supersedes the earlier ordinary-button nativeMenu extension, null-callback enablement, version-1-only protocol, direct application submenu overflow and deferred controller/lifecycle statements above. Remove NativeMenu/NativeMenuItem and the ordinary-button extension from the public API; preserve the native presenters and descriptor internals. D5 (public UIKit element-size API) is **not approved**. The complete admitted constructor/member subset and parameter classifications are in [the surface audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md); asynchronous observations, controller attachment, stale completions, real-bar overflow handoff and native snapshot rules in the amendment are normative for this slice.

Android retains AppCompat parent overflow and uses Compose Expressive for the requested application menu. UIKit uses initially configured UIButton/public performPrimaryAction on 17.4+, and public UIEditMenuInteraction with one noninline wrapper submenu for earlier iOS and overflow. That extra native activation is accepted. No hidden anchors, synthetic taps, custom rendering, retries or replay queue are authorized.

Implementation and acceptance are in progress. Actual Natively execution on iOS 16–17.3 is a hard fallback admission gate; execution of fallback code on a newer runtime or an older deployment target is not sufficient. D1–D4 implementation authorization does not assert that this gate has passed. Phase 15 remains open.

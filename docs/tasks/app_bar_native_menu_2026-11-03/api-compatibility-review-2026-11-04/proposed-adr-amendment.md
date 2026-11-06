# Proposed ADR-0047 correction — distinct native menu trigger

**Historical unapproved alternative.** The owner did not approve this
NativeMenuButton proposal. The settled ordinary-button correction remains;
the current recommendation/decisions are in
[menu-anchor-adr-proposal.md](menu-anchor-adr-proposal.md) and its linked assessment.
Do not implement this older alternative on the authority of this document.

**PROPOSAL ONLY. No replacement API implementation approval.** 2026-11-04.
Read with [the findings/provenance report](README.md) and
[complete candidate API audit](baseline-audit.md).

## Exact bounded decision text

Replace ADR-0047's public attachment/activation decision and its corresponding
constructor inventory with:

> Application menus use the Natively-specific NativeMenuButton below in existing
> AppBar leading/actions. Ordinary IconButton, including all four variants, keeps
> the pinned Flutter contract: null onPressed means disabled. Attaching a menu
> cannot override that rule. Remove the nativeMenu parameters added to IconButton,
> TextButton and Button by the pre-admission slice. NativeMenuButton has no
> onPressed/onLongPress callback because the native menu is its primary action.
>
> This is a distinct public configuration widget, not a Flutter MenuAnchor or
> PopupMenuButton implementation. It uses the existing configured-control element,
> AppBar button hosting, passive content projection, measurement, native menu
> descriptor, events, capability and lifecycle owners. Its implementation must not
> retain a public IconButton null-callback exception internally as a workaround.

Proposed exact constructor (public API proposal, not current support):

```dart
class NativeMenuButton extends NativeControl {
  const NativeMenuButton({
    super.key,
    required this.menu,
    required this.child,
    required this.tooltip,
    this.enabled = true,
    this.style,
    this.ios,
    this.focusNode,
    this.autofocus = false,
    this.statesController,
    this.onHover,
  });

  final NativeMenu menu;
  final Widget child;
  final String tooltip;
  final bool enabled;
  final ButtonStyle? style;
  final IOSButtonConfiguration? ios;
  final FocusNode? focusNode;
  final bool autofocus;
  final WidgetStatesController? statesController;
  final ValueChanged<bool>? onHover;
}
```

This signature omits implementation overrides; it is not compile-ready framework
code. Inherited NativeControl projection/element methods retain their existing
contracts and are not new application-facing menu controls.

All 11 constructor parameters and corresponding fields:

| Parameter | Proposed mapping / validation |
| --- | --- |
| key | Existing compatible Element/native identity rules; no cross-type retention promise. |
| menu, required | Existing NativeMenu rows/preferences; capability 1 and flat-row validation unchanged. Not nullable. |
| child, required | Existing supported passive AppBar content: projected Icon/Text or composed avatar subtree. Use the existing standard AppBar icon/configured-button native profile by default; explicit style/ios retain existing profile choices. One native button. Nested independent interactive controls still rejected; no arbitrary menu-row widget admission. |
| tooltip, required | Nonempty accessible/overflow/trigger label using the existing semantic label path. |
| enabled=true | Whole trigger; effective enabled = enabled && menu.items.isNotEmpty. Native disabled appearance/focus/activation and selection guards use that value. A nonempty all-disabled menu may open. |
| style | Existing audited ButtonStyle trigger subset and projection restrictions only. Omitted/cleared properties use existing native defaults; does not style menu rows. No new styleFrom or selectedIcon facade. |
| ios | Existing IOSButtonConfiguration profile and runtime fallback/no-op contract on the same native control; no new UIKit profile. Clearing uses existing native restoration. |
| focusNode | Existing focus association; caller-owned when supplied. No menu presentation authority. |
| autofocus=false | Existing visible native control focus request, not automatic menu opening. Overflow retains existing focus limitations. |
| statesController | Existing native trigger-state observation; caller/internal ownership and clearing unchanged. It cannot force pressed/focus/menu presentation. |
| onHover | Existing native visible-trigger observation; no menu-row hover callback. |

> Move enabled from NativeMenu to NativeMenuButton. NativeMenu retains only
> required List<NativeMenuItem> items and nullable iosPreferredElementSize. All
> eight NativeMenuItem fields/constructor parameters remain unchanged:
> id, label, materialIcon, sfSymbol, iconColor, enabled, checked, onSelected.
> A row is actionable only when its enabled flag and current callback permit it.
> Null/false/true checked remains plain/unchecked/checked; application State owns
> changes. It is a check-marked command, not the CheckboxMenuButton class.
>
> NativeMenuButton is admitted only in the existing AppBar leading/actions slots.
> The existing native button opens through native primary activation. Native
> platform components retain rendering, sizing, anchor placement, focus,
> accessibility, animation and dismissal. Android visible menus remain official
> Compose Material3 1.5.0-beta02 Expressive menus, automatic overflow remains
> AppCompat, and UIKit remains UIMenu/UIAction on the existing UIButton/bar item.
> Existing native APIs/defaults/explicit styling/no-op and older-runtime policy
> remain unchanged. No new dependency or ABI contract is introduced.
>
> Trigger updates retain compatible new-type State and native identity. Owner
> removal, route/search concealment, disabling, empty items and host reset use the
> current invalidation/dismissal owners. Native snapshots may retain decoration;
> current enabled membership and callback authority still govern selection.
> A re-enabled trigger never opens automatically. Menu removal uses empty items,
> trigger disablement, or replacing the widget; replacing its type follows ordinary
> reconciliation and does not promise retention across types.
>
> No programmatic presentation controller, open-state observation or lifecycle
> callback is admitted. Do not expose no-op MenuController methods or fake isOpen
> state. A later native controller/facade proposal must establish public UIKit
> mappings for both existing trigger paths and supported runtimes, plus observed
> native open/close semantics. No renderer or presentation synchronization loop.

Keep all existing native row/icon/tint/default-restoration/snapshot/token/current-
callback contracts, overflow behavior, build/dependency decisions and acceptance
requirements. Replace the old examples with the proposed icon/avatar examples in
README.md after approval and validation. No application grouping/submenu/shortcut,
mixed state, arbitrary row widget or standalone menu support is added.

## Approval record correction

Do not rewrite historical approval as a denial of the authorized native work.
Qualify ADR-0047's opening and approval section as follows:

> The 2026-11-03 owner message authorized the scoped menu implementation and
> Compose/build/native mapping adoption. The original written API required null
> callbacks and overrode ordinary button disabling. The owner subsequently
> clarified that IconButton(onPressed:null) must remain disabled and requested a
> correction proposal before replacement API implementation. The native work and
> evidence remain valid within their recorded scope; the public activation
> contract is under review. The exact null-callback exception was not separately
> affirmed in the recoverable owner approval wording. The correction is pending
> explicit approval, not approved by this document.

When approval arrives, append its actual wording/date and the bounded decisions
approved. Do not label this proposal accepted before that event.

## Minimum migration and acceptance inventory

1. `natively_widgets`: new public type/export, existing input/element adaptation;
   remove nativeMenu from seven ordinary button constructors and restore prior
   enabled semantics; move model enabled; retain existing native descriptor bytes.
2. Existing menu tests/fixture callers and public examples/docs migrate. Keep all
   current callback replacement, stale token, native identity, teardown, resource,
   disabled row and no-op assertions under the correct trigger type. Add pinned
   null-disabled oracle/regressions for ordinary IconButton variants.
3. Rerun focused framework, conformance, capability/transport/native and production
   input checks on both platforms after authorization. Reuse native reference and
   cost evidence with source provenance; it is not proof of the new facade.
4. Preserve Counter, sample, Xcode, concurrent work and all existing native menu
   implementation. No native button replacement, new native view type, mutation,
   event, capability version or measurement record. A newly discovered need beyond
   this boundary returns for approval.
5. Native accessibility and oldest-runtime acceptance gaps remain explicit.
   Phase 15 does not close with this correction.

Approval requested: the exact distinct widget, removal of the attachment API,
movement of whole-trigger enabled, and explicit controller/facade exclusions.
This review itself authorizes no production edit or device run.

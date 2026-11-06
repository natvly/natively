> Historical review/proposals below. The owner subsequently approved D1–D4 MenuAnchor (D5 excluded), and implementation is recorded in ../implementation/README.md. NativeMenuButton remains unapproved. Earlier statements that no replacement is approved describe the review date, not current status.

# Native menu API correction review — 4 November 2026

**Review and proposal only; replacement API NOT approved or implemented.**

2026-11-04 continuation: the owner explicitly rejects nativeMenu on ordinary
buttons; its removal and null-callback disabled behavior are settled. The earlier
NativeMenuButton recommendation below is **not approved and is no longer the
current recommendation**. Read the [concrete MenuAnchor assessment](menu-anchor-assessment.md),
[surface delta](menu-anchor-surface.md) and [pending ADR proposal](menu-anchor-adr-proposal.md).
The current consolidated recommendation resolves the two remaining decisions in
[older-iOS controller and automatic overflow behavior](two-decisions.md), backed
by [independent native input probes](two-decisions-probe/README.md). The iOS
16–17.3 execution gate is still pending; no replacement implementation is approved.
The original review below remains historical findings/provenance. Its no-device
statement applies to that initial review; the continuation used the separately
documented [narrow independent UIKit probe](controller-probe/README.md).

This review preserves the native implementation, tests and existing evidence.
It supersedes neither the approved Compose/UIKit mappings nor their dependency
decisions. No device operation was performed for this review. Phase 15 stays open.
Inspected branch: `phase/15-theme-adaptive-design`; HEAD:
`f98b218b2deb5e50b9140cb88ce71763717ddd91`. The branch was not switched.

## Findings, in severity order

### P1 — attaching a menu changes the meaning of null IconButton.onPressed

[`icon_button.dart:380`](../../../../packages/natively_widgets/lib/src/icon_button.dart#L380)
derives enabled state from `NativeMenu.enabled` and item presence when a menu is
attached. Consequently an `IconButton(onPressed: null, nativeMenu: nonemptyMenu)`
is enabled and opens a menu. All four constructors share this behavior.
This conflicts with the pinned Flutter contract and the owner's explicit
clarification. It is an observable behavioral incompatibility even though
`nativeMenu` is named as a Natively extension.

This is not confined to touch or one getter:

| Stage | Current source | Effect |
| --- | --- | --- |
| Validation | `text_button.dart:1075–1078` | Requires null onPressed/onLongPress; supplying an enabling callback is rejected. |
| Appearance/state | `text_button.dart:631–635,1766` | Removes disabled state and publishes enabled=true. |
| Dart focus eligibility | `text_button.dart:684–689` | Treats the menu trigger as eligible for focus despite null onPressed. |
| Android | `NativelyAndroidHost.kt:2955–2957,3040,3221–3225,5244–5245` | Enables the native item/control, installs the ordinary native click listener, and opens the menu through the same click path used by pointer, keyboard and accessibility activation. |
| UIKit | `NativelyIosHost.swift:4444–4445,4541–4550` | Enables the item and attaches UIMenu; UIButton uses showsMenuAsPrimaryAction. Native activation requires no Dart onPressed. |
| Selection | `text_button.dart:1165–1172`; Android `3200–3205`; UIKit `5975–5988` | Correctly guards current owner, enabled state and current row callback, but uses the changed trigger-enabled meaning. |

The native input implications above are source traces, not newly executed
keyboard/TalkBack/VoiceOver tests. Native components still own those interactions.
The implementation's enabled appearance is internally consistent with its changed
meaning; that consistency does not make the public meaning compatible.

### P1 — regression coverage currently protects the incompatible exception

[`app_bar_native_menu_test.dart:122–130`](../../../../packages/natively_widgets/test/app_bar_native_menu_test.dart#L122)
constructs the shared fixture with null onPressed. Lines 228–230 require its native
enabled property to be true. Lines 316–331 require a nonnull onPressed plus a menu
to throw. Those assertions encode the departure, rather than proving Flutter
compatibility. Retain these tests as historical evidence until a correction is
approved; then migrate the menu-specific assertions to the new menu trigger and
add independent null-callback regressions for every ordinary IconButton variant.
Do not delete callback/identity/teardown assertions to make a new facade pass.

### P2 — approval provenance is overstated; the written ADR contains the exception

The implementation **matches the current ADR-0047 text**, including its explicit
null-callback exception at lines 95–104. It **does not satisfy the owner's latest
required IconButton contract**. These are different findings.

| Record | Recoverable content | What it proves |
| --- | --- | --- |
| Original task in this chat | Native application menus, icon/avatar triggers, full Flutter audit, approval gate for public/architecture/wire changes. | Scope and process; no exact original Dart surface is recoverable from that message. |
| Current ADR-0047:43–104 | NativeMenu/NativeMenuItem; nativeMenu on seven button constructors; callbacks must be null; explicit override of null-disabled behavior. | Written proposed contract, not independent user approval of that semantic exception. |
| Current `proposed-api.md:60–80,95–137` | Icon and avatar IconButton examples using null onPressed and nativeMenu. | Recoverable earlier repository examples, now containing the implementation-era header. Their initial revision is not recoverable from Git. |
| Compose assessment amendment:3–6,106–118,181–183 | Bounded Android mapping proposal; separately identifies public/wire approval. | Assessment itself explicitly did not authorize implementation. |
| Owner implementation message in this chat | “I approve the scoped adoption described in that amendment”, followed by Compose beta02, compile SDK 37/build configuration, Counter Android configuration, generated configuration/registration, AppCompat overflow and UIKit; also instructs implementation of the complete approved menu slice. | Authorization for the scoped implementation and native mapping. It does not separately quote or affirm the null-onPressed exception. |
| ADR-0047:10–14,342–350 | Author-written assertion that the complete public contract was approved. | Cannot substitute for the owner's actual wording. It must be qualified when the correction is approved. |
| Latest owner instruction | Null onPressed must remain disabled; review/proposal only before further public implementation. | Unambiguous current requirement and approval boundary. |

`git log --all --oneline -- docs/adr/0047-appbar-application-native-menus.md
docs/tasks/app_bar_native_menu_2026-11-03/proposed-api.md` returns no revisions:
both paths are untracked at review time. The earlier broad composition reports
contain no NativeMenu/MenuAnchor/PopupMenuButton examples. An earlier baseline
approval prompt or a different original example cannot be recovered from the
available conversation/repository history. This review does not invent one or
claim that MenuAnchor had already been agreed.

### P2 — the earlier menu audit is incomplete and too broadly rejects candidates

The prior audit mentions CheckboxMenuButton without classifying its complete
surface. The mechanical review initially expected 33 PopupMenuButton parameters;
the pinned source has **31**. That was a review-check expectation error, not a
claim found in the earlier audit; the failed check is retained in review-checks.json.
The prior audit also groups
`MenuAnchor.builder` and `MenuItemButton.closeOnActivate`
with incompatible rendering behavior. A native implementation could support
restricted builder/item semantics; omission alone does not justify rejection.
The [replacement review audit](baseline-audit.md) covers every parameter and
relevant member, including the 15 CheckboxMenuButton parameters and the 26
MenuItemButton.styleFrom parameters. It distinguishes a possible future native
facade from currently approved support.

### P2 — the illustrative avatar uses an unavailable Natively widget

`ClipOval` exists (`clip_widgets.dart:69`) and `AssetImage` exists
(`decoration_image.dart:87`), but there is no exported Natively `Image` widget.
The user's Image constructor is valid Flutter syntax, not current Natively
support. Existing `SizedBox` / `ClipOval` / `DecoratedBox` / `DecorationImage`
composition is the supported passive-content alternative. The example below
uses that path; it does not admit Image as part of this correction.

## Recommendation and candidate comparison

Recommend one explicitly Natively-specific `NativeMenuButton` with its own
`enabled` property, reusing NativeMenu/NativeMenuItem and the existing configured
native button owner. Remove nativeMenu from ordinary button constructors and
restore their previous callback semantics. Move NativeMenu.enabled to the trigger.
This makes whole-trigger disabling and row disabling separate and unambiguous.
The exact proposed surface and ADR edits are in
[proposed-adr-amendment.md](proposed-adr-amendment.md).

| Candidate | Compatibility | Native fit / scope decision |
| --- | --- | --- |
| Current IconButton(nativeMenu:, onPressed:null) | Incompatible null-disabled behavior. | Native presentation works, public activation contract needs correction. |
| Require dummy nonnull onPressed, then ignore it or intercept it | Misleading callback authority; does not implement the user's callback. | Reject. Do not encode a menu-open marker as an arbitrary Dart closure. |
| IconButton.menu named constructor | Makes the exception explicit syntactically, but leaves an enabled IconButton whose onPressed is null and extends a Flutter-shaped class. | Reject in favor of a distinct type. |
| Proposed NativeMenuButton | Explicit extension, no Flutter class/signature parity claim. Ordinary IconButton remains unchanged. | Smallest bounded surface using the implemented descriptor, native button, lifecycle and event path. No presentation controller. Recommended. |
| User's MenuAnchor + IconButton builder | Valid pinned Flutter signatures; preserves ordinary null disabling. A bool handler used as CheckboxMenuButton.onChanged must accept bool? as required by Flutter's signature. | Viable candidate for a separate native controller/facade decision, not automatically unsupported. Needs real programmatic open/close and native lifecycle observation across both existing UIKit trigger paths and the supported OS floor. Not a syntax-only replacement. |
| PopupMenuButton | Flutter already separates menu-button enabled from item callbacks. Conceptually closer to automatic native primary-menu activation. | Full value/itemBuilder/entry/initial highlight/onOpened/onCanceled/State contract is larger than this correction. Do not give NativeMenuButton this Flutter name. |

The user's MenuItemButton and two-state CheckboxMenuButton content can map to
native labeled actions and native check state in principle. CheckboxMenuButton's
default `closeOnActivate` is **true**, not a persistent-menu promise. Its value is
application-owned; false→true, true→false when tristate=false. NativeMenu's existing
callback is a command notification, not that ValueChanged<bool?> signature. Mixed
state, arbitrary widget rows, rich leading controls, radio grouping and shortcuts
remain outside the current flat slice. Their essential actions must not be
silently dropped or substituted by disabled rows.

In the MenuAnchor candidate, the local `enabled` variable gates only the builder's
IconButton callback. MenuAnchor has no enabled parameter: that condition does not
by itself prevent another caller from invoking controller.open(), disable rows in
an already-open menu, or define dismissal on a trigger-disabled update. The
recommended native extension deliberately defines enabled=false as a whole-owner
selection guard as well as trigger disablement. Do not attribute that stronger
rule to Flutter MenuAnchor or infer it from the illustrative builder.

Full MenuAnchor cannot be claimed by implementing only the example. Its builder
is called on open/close; controller.isOpen and ancestor observation must reflect
native presentation. Flutter also defines coordinate-based open, child focus,
overlay scope, animation options and outside-tap policy. No such controller/wire
contract is implemented here. On Android the existing presenter can service native
open/close, but on UIKit the iOS 16 floor and both UIButton/UIBarButtonItem paths
still need a common public mapping. Apple's
[UIControl.performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction())
is a real programmatic path, available from **iOS 17.4** in the installed public SDK
(`UIControl.h:116`); it is not evidence of an iOS 16 or UIBarButtonItem mapping.
Public UIButton context-menu lifecycle hooks and dismissMenu are relevant
candidates, not an implemented MenuController. A separate proposal would resolve
that bounded question before admission. No fake isOpen state, synthetic gesture,
button replacement or Dart presentation replay is proposed.

## Concrete corrected examples — PROPOSED, not current support

In `AppBar.actions`, icon trigger with application-controlled checked state and
an independently disabled item:

```dart
NativeMenuButton(
  tooltip: 'Task Options',
  enabled: enabled,
  menu: NativeMenu(
    items: [
      NativeMenuItem(
        id: 'show-completed',
        label: 'Show Completed',
        checked: showCompleted,
        onSelected: onToggleCompleted,
      ),
      const NativeMenuItem(
        id: 'export',
        label: 'Export…',
        enabled: false,
      ),
    ],
  ),
  child: const Icon.adaptive(
    material: Icons.more_vert,
    sfSymbol: SFSymbols.ellipsis,
  ),
)
```

Avatar trigger, reusing existing passive content. The asset must be declared using
the existing asset mechanism. The avatar contains no interactive button:

```dart
NativeMenuButton(
  tooltip: 'Account options',
  enabled: enabled,
  menu: NativeMenu(
    items: [
      NativeMenuItem(
        id: 'profile',
        label: 'Profile',
        onSelected: onOpenProfile,
      ),
      NativeMenuItem(
        id: 'sign-out',
        label: 'Sign out',
        onSelected: onSignOut,
      ),
      const NativeMenuItem(
        id: 'manage-team',
        label: 'Manage Team…',
        enabled: false,
      ),
    ],
  ),
  child: const _AccountAvatar(),
)

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 32,
      child: ClipOval(
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/avatar.png'),
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}
```

This existing API stays disabled, cannot open a menu and needs no migration:

```dart
const IconButton(
  onPressed: null,
  icon: Icon.adaptive(
    material: Icons.more_vert,
    sfSymbol: SFSymbols.ellipsis,
  ),
)
```

## Ownership and retained updates

Existing abstractions inspected:
- IconButton/TextButton/Button, _ButtonInputs, _ConfiguredButtonElement,
  _ConfiguredButtonLayoutNode and existing passive AppBar content projection.
- NativeMenu/NativeMenuItem, membership tokens, NativeControlRootElement event
  dispatch, NavigationActivity, resource resolution and negotiated menu capability.
- Android NativeItem, NativelyAppBar, NativelyNativeMenu and AppCompat submenu
  projection; UIKit UIBarButtonItem/UIButton, UIMenu/UIAction and More projection.
- Existing FocusNode/WidgetStatesController attachment, native state observation
  and configured-control fitting/measurement.

Reason a new abstraction is necessary:
- A distinct public widget separates an automatic native-menu primary action from
  IconButton's callback-based enabled contract. It is a thin configuration facade
  over the existing element/control, not a new native view or presentation owner.

Ownership analysis:
- Dart owns: immutable content, trigger enabled intent, row enabled/check values,
  current callbacks and application State changes after selection.
- Natively owns: association with the existing AppBar slot/control, validation,
  descriptor/resource projection, continuous membership and current callback lookup,
  and teardown through the existing element and host owners.
- Native platform owns: presentation, anchor placement, window/insets, motion,
  focus/traversal, accessibility activation, selection interaction and dismissal.
Platform requirement being satisfied: retain the real native button's primary
menu interaction and invalidate obsolete actions without controlling native motion.
Why existing ownership is insufficient: it is sufficient for presentation and
lifecycle. Only the public widget's activation contract is wrong; no new queue,
coordinator, renderer, replay rule or synchronization mechanism is needed.

No public menu controller is proposed. Existing FocusNode and
WidgetStatesController are focus/state observers, not menu presentation
controllers; their existing attach/detach and caller/internal ownership remain.
No programmatic open/close, isOpen, onOpen/onClose or cancellation callback is
promised. This is an explicit scope boundary, not a no-op implementation of those
APIs. An old host lacking capability 1 must still reject before publication with
an upgrade path; essential actions must not disappear.

Retained updates keep the same compatible NativeMenuButton element, native button
and compatible avatar State. Native snapshots may keep old labels/tint/check/theme
decoration until reopening. Selection resolves the latest callback for a still
enabled continuous row membership; removal, disablement, clearing and disposal
invalidate stale actions immediately. Disabling the whole trigger blocks new
activation and all row callbacks and uses existing native dismissal requests.
It does not require synchronous disappearance of an OS-owned snapshot. Removal or
replacement tears down the old owner and requests native dismissal. Re-enabling
does not automatically reopen a menu.

Changing an old IconButton into the new widget is a **type replacement**, not a
compatible update. Do not promise State/native identity across that one-time API
migration or replacement back to an ordinary button. Keys alone do not override
the existing compatibility rule. Within the new type, content/style/menu updates
retain identity as before. An empty item list disables the trigger; nonempty
all-disabled rows may still be inspected. A menu cannot be cleared with `menu:null`
on the proposed constructor; use an empty items list, enabled=false, or replace
the trigger with the desired ordinary control. Each alternative has its declared
identity/lifecycle effect.

## Migration and verification plan after approval

Owning module: `natively_widgets`, with existing native hosts unchanged unless a
focused regression identifies an in-scope defect. No new ABI/capability version,
event, node/view type, dependency or measurement record is proposed.

| Affected area | Bounded migration |
| --- | --- |
| IconButton default/filled/filledTonal/outlined, TextButton/default/icon, Button | Remove the seven nativeMenu constructor parameters and matching fields; restore their prior ordinary enabled/callback semantics. Keep every unrelated parameter. |
| New NativeMenuButton | Route its configuration through the existing _ButtonInputs/_ConfiguredButtonElement and AppBar hosting admission, with the existing single native button and passive child. Do not implement it by constructing a public IconButton with a null-callback exception. |
| NativeMenu | Move whole-trigger enabled to NativeMenuButton; keep items and iosPreferredElementSize. NativeMenuItem and enum unchanged. |
| Descriptor/events | Populate the existing v1 descriptor enabled from trigger intent; preserve JSON keys, event bytes, resource mapping, token continuity, route gates and native guards. |
| Tests/callers | Migrate app_bar_native_menu_test.dart and task application/main.dart.txt; preserve current callback, stale-token, identity, removal, capability, tint and size assertions. Search found no production/example caller outside these task/test paths. Do not edit Counter or sample/Xcode files. |
| Documentation | Amend ADR-0047 activation/public contract and approval provenance only after approval. Update original examples/audit, API docs, compatibility/supported-surface entries and scoped roadmap ledger after verification. Preserve historical evidence with its original API/source hashes. |

Required regressions:
1. Pinned Flutter oracle and Natively: each ordinary IconButton variant with null
   onPressed has disabled state/appearance, no pointer/key/accessibility action,
   and no menu registration; also retain existing ordinary TextButton/Button rules.
   A nonnull onLongPress must not enable an IconButton whose onPressed is null.
2. New trigger: icon and stateful avatar open through actual native pointer,
   Enter/Space/D-pad and accessible activation; explicit enabled=false suppresses
   all activation and selection, while enabled rows/all-disabled menus follow
   their separate contracts. Verify native focus return and disabled traversal.
3. Checked command: null/false/true state; one selection invokes the latest callback
   once; application changes checked. No automatic checkbox/radio state machine.
4. Callback replacement while open; disable/remove/re-add row; disable/empty trigger;
   owner/route/search removal and reset; current guards reject old tokens without
   suppressing valid current callbacks. Native snapshots need not repaint.
5. Compatible new-type updates retain native control and avatar State; type
   replacement unmounts the old owner. No stacked windows/listeners after repeated
   opening; theme/tint/size clearing restores native defaults on reopening.
6. Both production platform mappings, automatic overflow, constrained placement,
   RTL, larger text, light/dark, reload/restart and existing transport checks.

Reuse the existing Compose/UIKit references, native parsing/guard tests, actual
input and transition evidence for unchanged presenters. Preserve their provenance:
they validate the old API's native implementation, not the corrected Dart facade.
The new facade still needs real application input on both platforms after approval
and renewed device authorization. Existing gaps in older-runtime and spoken
accessibility acceptance remain gaps. This review ran source/signature/provenance
checks only, not replacement implementation tests or device acceptance.

Flutter API verified: all four IconButton constructors, MenuAnchor, MenuController,
MenuItemButton including styleFrom, CheckboxMenuButton and PopupMenuButton;
complete parameter/member classifications are in baseline-audit.md. Existing
TextButton/ButtonStyle and popup entry audits are reused for unchanged surfaces.
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e` (read via git show; checkout unchanged).
Intentional deviations: explicit NativeMenuButton extension; native menu defaults,
placement/motion/accessibility and snapshots; no Flutter overlay/controller facade;
app-controlled checked command; Android visible Compose versus AppCompat overflow.

## Exact approval needed

Approve or revise the bounded replacement in proposed-adr-amendment.md:
1. Separate NativeMenuButton with the exact 11-parameter constructor; restore
   ordinary button semantics and remove their nativeMenu attachment parameters.
2. Move NativeMenu.enabled to NativeMenuButton.enabled; retain row configuration,
   native mappings, v1 descriptor/events/capability and existing guards.
3. Keep MenuAnchor/MenuController/MenuItemButton/CheckboxMenuButton/PopupMenuButton
   facades outside this correction, with the explicit later decisions in the audit.

AGENTS.md:174–192 requires approval for public compatibility changes and says an
agent-authored ADR is not automatic approval. The owner's latest instruction also
expressly limits this turn to review/proposal. Therefore the amendment is held for
approval; production code, existing tests/docs/evidence and protected files remain
untouched by this correction review. **Public API commit readiness: blocked by
the confirmed null-disabled incompatibility and pending correction approval.**

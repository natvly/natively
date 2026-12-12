# MenuAnchor / MenuController — concrete native mapping assessment

Assessment and proposal only, 2026-11-04. **No replacement API is approved or
implemented.** The owner has settled removal of `nativeMenu` from ordinary button
constructors and restoration of their null-callback disabled semantics. This
report does not reopen that decision. The earlier NativeMenuButton recommendation
is not approved and is superseded as a recommendation by this assessment.

Read with [the original findings and approval provenance](README.md), the
[complete pinned API audit](baseline-audit.md), the
[decision-specific audit delta](menu-anchor-surface.md), and the
[exact ADR proposal](menu-anchor-adr-proposal.md). Native code and existing evidence
remain intact. Phase 15 remains open.

## Follow-up status

The two remaining decisions have a selected native proposal in
[two-decisions.md](two-decisions.md), with new independent native touch/input
evidence. Real AppBar anchoring resolves hidden-trigger overflow; a non-inline
UIKit edit-menu wrapper preserves checks/icons on the probed runtime. Earlier
flat-edit failures below remain valid but no longer establish that every edit
arrangement loses those features. Older-runtime execution remains an acceptance
gate. The ADR proposal and surface now incorporate this result; neither is
approved or implemented.

## Findings first

| Severity | Finding and owning source | Consequence |
| --- | --- | --- |
| P1, settled correction | `icon_button.dart:380`, `text_button.dart:1065–1078`, and `app_bar_native_menu_test.dart:228–230,316–331` enable null-callback buttons and prohibit the enabling callback. | Remove the public extension from all seven ordinary constructors. Preserve selection, retention and teardown coverage while changing these incompatible expectations. The written ADR contains this exception; recoverable owner approval does not separately establish approval of it. |
| P1, admission boundary | `NativelyAndroidHost.kt:2909–2911,3057–3074,3220–3244` and `NativelyIosHost.swift:4587–4612` expose application rows directly in native automatic overflow. That activation does not run a trigger's Dart `onPressed`. | Simply retaining this projection under MenuAnchor would bypass the builder callback when the button overflows. It would also leave `isOpen` without an equivalent submenu lifecycle. This is a real semantic conflict, not an absent convenience abstraction. Do not conceal it behind the new API name. |
| P1, availability boundary | Public `UIControl.performPrimaryAction()` is iOS 17.4+. The current glyph-only UIKit path is a `UIBarButtonItem`, whereas avatar composition uses a `UIButton` (`NativelyIosHost.swift:4108,4420–4445`). | A modern visible-button controller path exists. It requires selecting the existing configured UIButton path from initial mount for MenuAnchor triggers, not replacing the button at opening. It does not establish the same controller contract for iOS 16–17.3 or a hidden overflow item. |
| P2, explicit compatibility deviation | Flutter's raw anchor changes its overlay state synchronously; native commands cross Natively's commit/event boundary. Flutter repeated open closes/reopens (`raw_menu_anchor.dart:718–818`). | `isOpen` must report observed native presentation, not optimistic Dart intent. Immediate reads after `open()` and repeated requests during transition cannot promise Flutter timing. |
| P2, evidence limit | The narrow independent UIKit probe exercises public programmatic APIs on iOS 26.4, including cancellation and teardown. It does not run Dart, real touch, keyboard, VoiceOver, iOS 17.4 or iOS 16. | It answers the architecture question, not replacement acceptance. Preserve earlier application/native evidence with its original provenance and run new end-to-end acceptance after approval. |

Paths in the table are relative to their owning source directories: widget files
under `packages/natively_widgets/lib/src/`, tests under that package's `test/`,
Android under `native/android/src/main/kotlin/com/natively/android/`, and UIKit
under `native/ios/Sources/NativelyIos/`. Line references describe the inspected
working tree, not committed revisions.

## Current recommendation

Approve the bounded MenuAnchor/MenuController direction, callback-controlled
automatic overflow and native real-bar anchoring, with public UIKit edit-menu
non-inline wrapper fallback and explicit extra native step. Retain modern visible
UIButton primary-menu and existing Android Expressive presenters. Do not choose
NativeMenuButton or reduce to visible-only/newer-OS scope by default.

The exact native results, remaining iOS16–17.3 execution gate, lifecycle rules and
choices requiring approval are consolidated in [two-decisions.md](two-decisions.md)
and the updated [ADR amendment](menu-anchor-adr-proposal.md). Initial findings
about the existing implementation remain useful; their previous no-anchor/flat
edit-menu inference is superseded by the bounded follow-up. No production
replacement or cross-floor public acceptance is claimed.

## What already exists; exact additions

Existing abstractions inspected:

- `_AppBarSlotElement.scopedChildElement` and `_appBarTerminal`,
  `native_subtree_host.dart:30–89`: normal component/inherited wrappers remain
  transparent; supported terminal buttons use the same hosted control Element.
- `_ConfiguredButtonElement`, `text_button.dart:543–720,1065–1172`: native ID,
  ordinary events/focus/state, composition, menu projection, continuous membership
  tokens, current callback lookup and selection authority.
- `Element.updateChildren`, `natively_framework/lib/src/element.dart:428`:
  existing keyed/type-compatible child reconciliation. No new key algorithm.
- `NativeControlRootElement.queueMutation`, `native_control.dart:2515`, and
  `AppBarSearchController`, `app_bar_search.dart:118–151`: existing deferred commit,
  current-owner predicates and native events. Reuse the scheduling boundary,
  not SearchController's different public disposal contract.
- `NativelyAppBarMenu`, `NativelyNativeMenu.kt:77–175`, owned by NativelyAppBar:
  one passive ComposeView, actual View bounds, official Expressive popup and
  position provider, native dismissal, existing disposal and visibility guards.
- Android native-item/toolbar/leading owners and current-selection guards,
  `NativelyAndroidHost.kt:3190–3280`.
- `NativelyConfiguredButton` in `NativelyMeasurementHost.swift`, AppBar prepared
  controls/subtree slots, and guarded UIAction selection in
  `NativelyIosHost.swift:4420–4558,5975–5988`.
- Existing platform-neutral mutations/FFI and Dev transport, descriptor parser,
  capability version and application-host reset paths.

Reason a new abstraction is necessary:

- The public builder/controller and menu declaration widgets do not exist.
  They express application intent and row declarations, not another presenter.
- Neither the current descriptor nor selection-only event expresses an imperative
  open/close request or a native lifecycle observation. Reusing a durable property
  as an opening command would replay stale intent on unrelated rebuilds.
- The native UIKit glyph bar item has no public imperative menu-opening API.
  Existing configured-button hosting is the minimum eligible native alternative.

| Owner / file | Bounded change after approval | What remains owned there |
| --- | --- | --- |
| `natively_widgets`: new menu facade library part and package export | MenuAnchor State, MenuController, inherited association, restricted row declaration Elements. | Public content/intent and current callbacks. |
| `text_button.dart`, `native_subtree_host.dart`, `app_bar.dart` | Nearest scope registration from the existing configured button; validate one eligible terminal; project reconciled rows through existing descriptor/selection path. | Native button ID, hosting, focus, sizing and ordinary event dispatch. No menu field on a button constructor. |
| `icon_button.dart`, `text_button.dart`, `button.dart` | Remove seven constructor parameters/fields and menu-derived enabled overrides. | Ordinary button contracts, including null-disabled IconButton. |
| `natively_framework` | Reuse Element/InheritedElement and updateChildren; no package change expected. | Reconciliation identity and compatible State. |
| `natively_native_model`, `natively_ffi`, both host decoders | One menu request mutation and lifecycle event; capability 2. | One canonical model and both transports; exact proposal in ADR document. |
| `NativelyNativeMenu.kt`, `NativelyAppBar.kt`, Android host | Existing presenter accepts imperative requests; observe native popup content entry/disposal, preserve ordinary onPressed listeners. | Compose rendering, placement, animation, focus, Back/outside dismissal and accessibility. |
| `NativelyMeasurementHost.swift`, UIKit host | Existing configured UIButton from initial mount, public primary action/context-menu hooks with `super`, edit interaction delegate on actual button or real bar; request eligibility and actual lifecycle reporting. | UIKit UIMenu/UIAction presentation, fitting, dismissal, animation and accessibility. |

## Builder attachment, identity and measurement

MenuAnchor is a normal StatefulWidget wrapping an inherited association. Its
builder returns the ordinary supported IconButton/TextButton/Button, directly or
through normal Stateless/Stateful/Inherited wrappers. The existing AppBar terminal
resolver reaches the same `_ConfiguredButtonElement`. A Row/Stack containing
several potential controls, nested independent interactive children, arbitrary
anchor rectangles and nested MenuAnchors are not part of this slice.

The logical anchor is the **retained native ID of that existing button**, not
MenuAnchor widget bounds or a new native view. The physical presentation source
is that current visible native button, or its real attached parent AppBar for a
current overflow action, as specified in two-decisions.md. Register exactly one terminal
button with the nearest scope. Duplicate or missing eligible terminals fail
clearly during development. Passive avatar content remains inside that button's
existing composed subtree and cannot become a second gesture target.

On UIKit, association chooses the existing configured UIButton profile before
first native mount, including a simple icon. Keep that control across compatible
icon/avatar/configuration updates. Do not obtain private UIBarButtonItem views or
swap an item into a UIButton only when `open()` is called. This representation
change needs native measurement/appearance acceptance against the existing glyph
bar-item profile; it is not a claim that those two profiles are pixel-identical.
Android retains its existing View/actionView/leading-control representation.

Menu row declarations use ordinary `updateChildren` reconciliation in a non-layout
branch owned by the anchor scope. A small declaration Element has no native View
or LayoutNode and cannot paint, measure or focus a menu row. Key + runtimeType
retain a declaration's continuous membership token; unkeyed rows follow existing
positional rules. Removing/re-adding or changing type gets a new token. The
builder/control branch remains the AppBar terminal; row declarations are not
additional AppBar actions. No framework reconciliation rule changes.

MenuAnchor owns an omitted internal MenuController; a supplied controller remains
caller-owned and attaches to at most one live anchor. **There is no dispose()
method on the pinned MenuController.** Detach it on replacement/removal. A stable
anchor/controller/trigger preserves ordinary State and native identity. Removing
or replacing the association invalidates pending commands and native callbacks;
removing the native owner also uses existing native dismissal/disposal paths.

## Public native controller paths and lifecycle

The current selected mappings and complete request/observation/teardown rules
are in [the consolidated decision](two-decisions.md#selected-platformruntime-table-proposed-integration).
They replace the earlier visible-only/flat-edit-only boundary here. The original
[controller probe](controller-probe/README.md) remains evidence for modern
programmatic UIButton behavior and native stale completion; the
[new native probe](two-decisions-probe/README.md) establishes real-bar handoff and
non-inline native fallback behavior on the available runtimes. Neither proves
new production facade integration or iOS16–17.3 execution.

## Menu rows, current state and explicit styling

`menuChildren` accepts direct MenuItemButton and CheckboxMenuButton declarations,
not arbitrary row subtrees. Extracted application components may build the whole
MenuAnchor, but custom row-widget expansion, nested application menus, dividers,
groups and arbitrary leading/trailing controls are not newly admitted. Existing
AppBar action grouping and native overflow container grouping are separate.
ADR-0047 currently admits flat rows, not application grouping.

- MenuItemButton: nonempty plain Text child supplies the label; nullable
  onPressed determines enabled. Optional leadingIcon accepts the existing
  supported Icon resource projection only. The platform resolves icon size,
  placement and disabled treatment. An explicit supported Icon.color maps to the
  existing native image-tint path; clearing restores native tint defaults.
  Row text styling/custom layout or an Icon's unsupported size/weight/semantics
  override is rejected, not silently discarded. Existing icon availability and
  material/SF fallback rules remain; unavailable decoration cannot drop the action.
- CheckboxMenuButton: value is nonnull bool in this slice; null/tristate is not
  admitted. Null onChanged disables the row. Current false selects true; current
  true selects false. Application State owns the value. UIKit uses UIAction.state,
  Android uses the existing official checkable item. Native visuals and AX do not
  promise Flutter's drawn leading Checkbox. No invented leadingIcon parameter.
- `closeOnActivate:true` uses native selection dismissal. False is not admitted
  across this slice; do not accept and ignore it. Native dismissal can still be
  animating when Dart receives the row callback.
- Reuse the existing 8-byte token event and current-membership lookup. For every
  valid selection, resolve the latest row configuration and callback exactly
  once. A removed/disabled row, disabled owner or stale token invokes nothing.
  Replacing a callback without breaking identity uses the new callback; removing
  then re-adding the same key does not revive a stale action.
- Native open menus can retain their original label/icon/check/theme snapshot.
  Membership/enabled/current callback authority is current even when decoration
  is a snapshot. Checkbox next value is computed from the **current** declaration,
  not an old displayed value. Reopening uses current content and theme. Do not
  force an active menu to rebuild or re-present for parity.
- Keep existing trigger ButtonStyle/IOS configuration support and default
  restoration. Native menu geometry, motion, typography, focus and dismissal stay
  native. The proposed minimum facade does **not** expose full MenuStyle or row
  ButtonStyle. The existing native preferredElementSize implementation is
  preserved, but its old public NativeMenu property has no Flutter-shaped slot in
  this minimum proposal; retaining a separate explicit preference surface needs
  a specific approval decision, not an invented MenuStyle property.

## Working-shaped proposed examples (not current exported APIs)

The following has verified baseline names/types for the proposed subset. It is
not a claim that these examples currently compile against Natively. The AppBar
actions use case follows the proposed callback-controlled overflow table in
two-decisions.md, including its native wrapper/bar-placement deviations. `enabled=false`
leaves the whole native trigger disabled; enabled items cannot override it.

```dart
class TaskOptions extends StatelessWidget {
  const TaskOptions({
    super.key,
    required this.enabled,
    required this.showCompleted,
    required this.onShowCompletedChanged,
  });

  final bool enabled;
  final bool showCompleted;
  final ValueChanged<bool?> onShowCompletedChanged;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        CheckboxMenuButton(
          key: const ValueKey('show-completed'),
          value: showCompleted,
          onChanged: onShowCompletedChanged,
          child: const Text('Show Completed'),
        ),
        const MenuItemButton(
          key: ValueKey('export'),
          onPressed: null,
          child: Text('Export…'),
        ),
      ],
      builder: (context, controller, child) {
        return IconButton(
          tooltip: 'Task Options',
          onPressed: enabled
              ? () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                }
              : null,
          icon: const Icon.adaptive(
            material: Icons.more_vert,
            sfSymbol: SFSymbols.ellipsis,
          ),
        );
      },
    );
  }
}

class AccountOptions extends StatelessWidget {
  const AccountOptions({
    super.key,
    required this.enabled,
    required this.onOpenProfile,
    required this.onSignOut,
  });

  final bool enabled;
  final VoidCallback onOpenProfile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          key: const ValueKey('profile'),
          onPressed: onOpenProfile,
          child: const Text('Profile'),
        ),
        MenuItemButton(
          key: const ValueKey('sign-out'),
          onPressed: onSignOut,
          child: const Text('Sign out'),
        ),
        const MenuItemButton(onPressed: null, child: Text('Export…')),
      ],
      builder: (context, controller, child) {
        return IconButton(
          tooltip: 'Account options',
          onPressed: enabled
              ? () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                }
              : null,
          icon: const _AccountAvatar(),
        );
      },
    );
  }
}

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

Declare the avatar asset using the existing asset mechanism. Natively does not
currently export Flutter's `Image` widget; do not use the illustrative
`Image(image:AssetImage(...))` form as evidence of existing support.

An ordinary disabled button stays ordinary and cannot open anything:

```dart
const IconButton(
  onPressed: null,
  icon: Icon.adaptive(
    material: Icons.more_vert,
    sfSymbol: SFSymbols.ellipsis,
  ),
)
```

External control uses the actual pinned pattern: a State owns a MenuController
instance, passes it as `controller:`, and calls open/close after attachment. There
is no `dispose()` call or `MenuController.of()`. This proposal deliberately rejects
programmatic opening of a disabled native trigger, a restriction Flutter's
independent raw anchor does not impose.

## Candidate comparison

| Concern | Recommended direction: bounded MenuAnchor | Earlier NativeMenuButton proposal |
| --- | --- | --- |
| Familiar button behavior | Ordinary callback controls visible activation; null disables; no button constructor extension. | Distinct primary-menu control; ordinary buttons unaffected. Does not deliver the requested builder/controller composition. |
| Native rendering/placement | Same implemented Compose/UIKit presenters and actual button; no Dart menu drawing. | Same presenters. |
| New public surface | 7-parameter anchor, restricted 5-parameter row constructors, controller subset; complete classification in companion audit. | 11-parameter Natively-specific widget plus NativeMenu models and preference enum. No Flutter menu composition claim. |
| New protocol | Imperative request, native lifecycle event and capability 2; no new transport or queue. | Existing version 1 selection-only descriptor sufficient; no observed controller contract. |
| UIKit | Existing configured UIButton from mount; >=17.4 primary public opener, 16+ edit wrapper/bar fallback with old-runtime acceptance gate. | Native primary UIMenu button/bar item works at existing floor; no programmatic controller promise. |
| Overflow | Plain current trigger action, then real-bar native presentation; conditional intent preserved. UIKit wrapper/native placement differences explicit; production acceptance pending. | Existing direct native submenu semantics fit a distinct primary-menu control, explaining its concrete advantage rather than just lower cost. |
| Updates/selection | Reuse descriptor snapshot, current row tokens/callback authority, teardown; keys use existing row Element reconciliation. | Reuse same existing authority with application row IDs. |
| Compatibility deviations | Native asynchronous observation/animation/focus, restricted content, UIKit native wrapper/bar anchoring, older-runtime acceptance gate; repeated-open behavior differs. | Not a Flutter menu API at all; no controller/builder semantics. |
| Migration | Seven removals; replace models with declarations, stable IDs with keys, callbacks with builder plus row callbacks; keep native menu implementation. | Seven removals; wrap existing menu model in a different primary trigger. |
| Tests | Ordinary-button fidelity + anchor/controller/row conformance + protocol/native lifecycle and input. | Ordinary-button fidelity + distinct trigger/model tests; does not validate requested controller pattern. |

The ordinary PopupMenuButton alternative is also Flutter-shaped and has a
separate enabled flag, but adds itemBuilder/value entries and result/cancel
semantics. It is not a drop-in alias for MenuAnchor, nor an excuse to skip this
assessment. The existing complete audit remains authoritative for its 31
parameters; no additional facade is admitted here.

## Ownership analysis

- Dart owns: application intent, enabled callbacks, labels/resources, current
  checked values, compatible State, controller attachment and current callbacks.
- Natively owns: validation/association, keyed row reconciliation, existing
  descriptors/tokens, command transport and current-owner guards, delivering
  native lifecycle observations to the right live controller.
- Native platform owns: actual presentation/configuration, position/insets/edge
  fitting, native sizing/scrolling, focus/accessibility, animation, selection and
  dismissal. Native snapshots are allowed.

Platform requirement being satisfied: open the official native menu from a
retained native control, observe the real native lifecycle, and never dispatch a
removed/disabled/currently unauthorized action.

Why existing ownership is insufficient: current ownership already suffices for
native primary menus and selection; it lacks only the public composition
association and imperative/lifecycle messages. It does **not** justify adding a
second presenter, desired-state replay, acknowledgement loop, presentation queue,
animation timer, focus-derived state or navigation coordination.

## Bounded implementation and regression plan after approval

1. Record actual approved decisions in ADR-0047; qualify its overstated original
   approval provenance. Do not treat this report as approval.
2. Preserve failed/incompatible tests as historical evidence; add independent
   pinned Flutter fixtures for null-disabled buttons and admitted row behavior.
   Build the facade with existing Element reconciliation and selection authority.
3. Add/round-trip the one command and one event in both transports/host decoders;
   reject malformed/unknown-capability input before changing live state.
4. Add native observation and UIKit configured-button mapping through existing
   owners; no replacing a button on open. Implement the selected real-bar overflow and edit-wrapper paths only after
   approval; pass their production and older-runtime gates before admission.
5. Migrate only task-owned callers, fixture text, API docs and tests. Protected
   Counter Dart/example, sample app and Xcode changes remain untouched. Production
   native presenters are adapted narrowly, not discarded or rewritten.
6. Run the following focused matrix. Publish API status only after conformance
   and both native acceptance paths pass; retain failures with their provenance.

| Area | Required regression / independent evidence |
| --- | --- |
| Ordinary buttons | All four IconButton variants null-disabled; TextButton/Button retain their own existing ordinary contracts; pointer, keyboard and AX cannot activate disabled controls. No menu parameter remains. |
| Visible trigger | Icon and supported avatar; callback runs once and decides open/close; no callback means disabled; controller cannot override disablement; no long-press/context-menu bypass. |
| Rows | Plain/check commands, false/true, disabled/null callbacks, label/icon/tint clearing, all-disabled nonempty menu, empty/clear; reject mixed state, arbitrary content and closeOnActivate=false. |
| Authority | Callback replacement, checked value replacement, keyed reorder, unkeyed update, removal/re-add, duplicate/stale event, disabled row/trigger while open. Current callback at most once. |
| Controller | Internal/external ownership, duplicate attachment error, lookup dependency distinction, async open/close, canceled/interrupted opening, duplicate requests, stale dismissal completion, close during opening, open during closing, trigger/controller replacement. |
| Retention/teardown | Stable key/type preserves declaration and button identity/State; remove/clear/route/search concealment/reset dismisses; no post-disposal callback; re-enable/reload never reopens from stale request; hot restart resets owners. |
| Native layout/input | Independent native reference vs production flows: light/dark, RTL, larger text, narrow bar/edge fit, keyboard/D-pad/TalkBack, UIKit accessibility/focus return, Back/outside dismiss; no invented Flutter traversal or animation claim. |
| Overflow | Prove the approved outcome for a trigger moving into/out of overflow, current callbacks/actions, disabled states, open observation and no silent action loss. A visible-only test cannot pass this requirement. |
| Compatibility | Android supported floor; iOS preferred path and approved older-runtime behavior/capability alternatives. No unknown command to old hosts, no missing-API-only exception or essential-action no-op. |
| Integration | FFI/Dev parity, payload validation, existing configured/AppBar measurement, native identity, search/navigation/progress coexistence, generated project + Counter Android builds, reload/restart. Reuse unrelated valid evidence explicitly. |

No new release/startup/memory cost is measured by this assessment. The approved
Compose dependency remains unchanged. Earlier integrated size measurements and
the separately labeled 831,146-byte disposable-probe result retain their original
scope; this facade proposal does not turn either into new acceptance evidence.

## Primary references and stop point

- Pinned Flutter files/complete inventories: [baseline audit](baseline-audit.md).
- Apple [performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()),
  [showsMenuAsPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/showsmenuasprimaryaction),
  [UIButton.menu](https://developer.apple.com/documentation/uikit/uibutton/menu),
  [isHeld](https://developer.apple.com/documentation/uikit/uibutton/isheld),
  [UIContextMenuInteraction](https://developer.apple.com/documentation/uikit/uicontextmenuinteraction),
  [UIEditMenuInteraction](https://developer.apple.com/documentation/uikit/uieditmenuinteraction),
  [WWDC22 edit-menu presentation](https://developer.apple.com/videos/play/wwdc2022/10071/).
- Official pinned [Material3 1.5.0-beta02 source archive](https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3/1.5.0-beta02/material3-1.5.0-beta02-sources.jar),
  `commonMain/androidx/compose/material3/Menu.kt:208–240`; existing completed
  [Compose assessment](../../app_bar_native_menu_compose_assessment_2026-11-03/README.md)
  supplies dependency/runtime evidence, not repeated here.
- Apple [Menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus)
  and Material [menus guidance](https://m3.material.io/components/menus/overview)
  remain design guidance. They do not establish a programmatic opener, hidden
  anchor lifecycle, edit-menu checkmark support, or a Flutter controller contract.

Research stops after the bounded follow-up: the native controller path,
selected edit-wrapper fallback and callback-controlled real-bar overflow mapping
are identified in two-decisions.md. No wholesale Compose migration or new API implementation occurred.

Flutter API verified: complete prior IconButton/menu candidate audit plus the
decision-specific classifications in menu-anchor-surface.md.
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations proposed: restricted declarative native content, native
visuals/focus/motion, asynchronous observed lifecycle, no programmatic opening of
disabled controls, idempotent/restricted transition requests, real-bar overflow anchoring and UIKit wrapper fallback, with older-runtime
execution and production acceptance still pending.

## Assessment-only checks

The follow-up's current check record is
[two-decisions-probe/checks.json](two-decisions-probe/checks.json), including three
passing native UIKit touch tests, Android handoff input, current documentation
syntax/link checks and nine matching protected-file hashes. The earlier record
below retains its original scope and provenance.

[Reproducible check record](assessment-checks.json) and the
[probe evidence](controller-probe/README.md) retain source/evidence hashes, compile
results and failed fixture/capture attempts. Three archived Swift variants compile;
two proposed Dart examples parse and pass formatting after wrapping the standalone
expression as a declaration. This is syntax/format validation, not analysis or
compilation against unavailable replacement APIs. Local Markdown links resolve.
Protected native/Dart/example/Xcode files match the assessment checkpoint. No
production framework tests or new application acceptance are claimed.

> Historical decision proposal below, subsequently approved as D1–D4 on 2026-11-04 and implemented experimentally. Current behavior/examples and acceptance gaps are in ../implementation/README.md and ../proposed-api.md. The older-runtime gate remains open.

# Two remaining menu decisions — consolidated recommendation

2026-11-04. Assessment/proposal only. This updates the earlier MenuAnchor
assessment; no replacement public API, command, host lifecycle or production
presenter has been implemented. Removing nativeMenu from ordinary buttons and
preserving null-callback disabled behavior are settled. NativeMenuButton remains
unapproved. Phase 15 remains open.

## Recommendation

Select the bounded MenuAnchor/MenuController composition, including automatic
AppBar overflow callback activation. Keep the existing Expressive and UIKit
presenters and button identities. Add an actual-AppBar anchor alternative when
the logical trigger is in overflow. Use public UIEditMenuInteraction with one
non-inline native UIMenu wrapper for the earlier-iOS controller fallback and
UIKit overflow handoff. This adds a native submenu activation before the
application rows; it does not add application-declared nesting to the public API.

This removes the earlier assumption that a hidden button means there is no valid
native anchor: the real Toolbar/UINavigationBar is a public, attached View. It
also removes the earlier assumption that every edit-menu arrangement necessarily
loses visible checks/icons: a non-inline native submenu preserves them on the
probed runtime. Flat and displayInline edit menus did not.

Approve the fallback contract and integration plan separately from claiming
runtime acceptance. Public API availability and an iOS-16 deployment-target build
are established; execution of this nested fallback on iOS 16–17.3 is still an
acceptance gate. No such runtime is installed in the authorized simulator set.
Do not raise the framework floor, no-op essential open actions, or describe this
as verified older-runtime support. If that runtime fails the listed essentials,
return the concrete failing behavior for a decision before public admission.

## Findings and evidence

| Finding | Verification | Effect on decision |
| --- | --- | --- |
| UIControl.performPrimaryAction is public starting iOS 17.4. Ordinary tapping a primary-menu UIButton on earlier iOS is a different operation. | Official API availability and SDK; previous controller probe. | Retain modern visible-button mapping. Do not sendActions, synthesize a press, or claim earlier imperative support from native tapping. |
| UIContextMenuInteraction exposes public dismissal/update/location, no corresponding public imperative opener. UIBarButtonItem has no equivalent public opener. | Public UIKit declarations, prior scoped audit. | Use existing configured UIButton at initial mount for controller triggers; no private bar-item View or replacement at opening. |
| UIEditMenuInteraction presentEditMenu/dismiss and delegate animator callbacks are public iOS 16+. Present explicitly dismisses any existing menus before the new menu. | Official UIKit docs; deployment-target-16 build; native probe. | A generic attached button or navigation bar can own this interaction. No handoff queue or animation timer is required. |
| Flat edit-menu touch arrangement omits supplied visible checks and icons; preferredElementSize.large and displayInline did not fix it. | Inspected flat screenshots and logs, retained failed alternative. | Do not call flat fallback equivalent; keep element-size exposure separate. |
| Non-inline UIMenu inside UIEditMenuInteraction opens a native vertical submenu with selected check, supplied image and disabled Export. | iOS 26.4 actual touch tests, native AX dump, screenshots and selection/dismissal logs. | Select native wrapper fallback, with one extra step explicitly disclosed. Availability is not proof of behavior on 16–17.3. |
| UIKit More can invoke an ordinary UIAction callback which may decline, or present this edit interaction on the real navigation bar. | Probe: buttonAttached=false, realHostAttached=true, native presentation, one current selection, dismissal completion; decline test has no presentation. | Replace direct application UIMenu projection for MenuAnchor with an ordinary current trigger action, preserving automatic overflow. No hidden button anchor. |
| Android plain Toolbar overflow invokes its callback before closing the parent. Callback can present the official Expressive popup from the actual Toolbar. | Actual D-pad/Enter callback, attached Toolbar, native popup entry/selection/disposal and inspected screenshot. Public AppCompat source agrees. | Keep parent AppCompat; open child Expressive from real Toolbar. Do not depend on a fabricated overflow dismissal completion. |
| AppCompat addSubMenu cannot gate child opening merely by returning true from its parent callback. | Pinned 1.7.0 MenuBuilder.performItemAction invokes the item, then dispatches the submenu regardless of the invoked result. | A MenuAnchor overflow representation must be a plain trigger row, not a direct submenu that bypasses application intent. |

Evidence and exact reproduction: [two-decisions-probe/README.md](two-decisions-probe/README.md).
The new evidence is **independent native probes, not implemented Natively support**.
The previous full application/native evidence retains its original provenance.

## Selected platform/runtime table (proposed integration)

| Platform/runtime and location | Ordinary activation and public open | Public close / observation | Native difference / validation |
| --- | --- | --- | --- |
| Android API 24+, visible icon/avatar | Current ordinary button callback; controller request uses retained actual View bounds and existing official Expressive popup/provider. Programmatic request needs no tap. | Existing presenter dismissal; popup content entry/disposal, including native exit. Back/outside/selection remain native. | Existing approved Compose build/runtime. New facade/transport acceptance pending. |
| Android API 24+, automatic overflow | Plain AppCompat trigger MenuItem invokes current onPressed; callback may decline. Controller request uses the real attached Toolbar bounds. | Same application-menu lifecycle, never parent overflow visibility. | AppCompat parent and Expressive child differ visually. Bar-relative placement replaces per-hidden-button placement. Native synchronous callback handoff verified on API 36; older API acceptance reused only where applicable. |
| iOS 17.4+, visible icon/avatar | Ordinary callback first; controlled public performPrimaryAction on retained configured UIButton with current UIMenu. Restore ordinary primary-action policy immediately; reject unrequested native menu configurations. | UIContextMenuInteraction.dismissMenu; public UIButton context-menu hooks and matching configuration animator completion. | Prior independent programmatic probe verifies mapping on 26.4; actual facade/input tests pending. Native tapping alone is not the controller implementation. |
| iOS 16–17.3, visible icon/avatar | Ordinary callback or programmatic controller request calls presentEditMenu on actual UIButton; single non-inline native wrapper opens application rows. | dismissMenu and public edit-menu delegate willPresent/willDismiss plus matching completion. | Extra native submenu step; native edit parent and context submenu appearance. Target-16 compile and 26.4 execution only; 16–17.3 runtime checks remain mandatory. |
| iOS 16+, automatic More overflow | Ordinary current UIAction callback; it may decline. open uses edit interaction attached to the real UINavigationBar with its bounds as target rect, then the same native wrapper. No hidden customView needed. | Same edit interaction lifecycle. UIKit present dismisses current menus. | Full-bar native placement rather than the private More button rect. More → wrapper → application rows. Actual touch/selection/decline verified 26.4; earlier runtime acceptance pending. |
| Host lacks version-2 controller capability | Do not send unknown requests. | No fabricated lifecycle. | No silent essential-action no-op or OS-only exception is proposed. Cross-floor public admission requires the approved native path and tests; old version-1 hosts must update before using this facade. |

The public menu label is the trigger's existing semantic overflow label/tooltip
projection. Require a nonempty existing trigger accessible/overflow label for this
slice, including icon/avatar triggers. Do not invent MenuAnchor.title or a label
from an asset filename. An asset-only avatar has no native overflow image; its
semantic text action remains available. Where current icon projection supplies a
native image, retain it. Existing AppBar grouping/capacity remains native. No
pinning every action visible, clipping, dropped actions or scope reduction.

## Lifecycle, identity and request rules

- **Association:** one MenuAnchor/controller association attaches to one existing
  configured button Element/native ID. Rows use existing Element key/type
  continuity and button-scoped membership tokens. No native row layout subtree.
- **Eligibility:** current owner and association, enabled ordinary callback,
  nonempty rows, published current AppBar, attached visible AppBar and no search
  concealment. Use the actual trigger if currently attached/visible in its slot;
  otherwise its real parent AppBar for a current overflow-capable action. A
  detached hidden control alone is not an anchor. A removed logical action is
  never eligible merely because the bar survives. No focus inference.
- **Activation:** pointer, keyboard and accessibility all use ordinary native
  primary activation → current Dart onPressed. Overflow uses the same current
  callback authority. It may do nothing or conditionally request opening. Parent
  overflow does not change this controller's state or fire its callbacks.
- **open():** one native request, also callable without any tap after attachment.
  It does not invoke the trigger callback itself. Disabled/empty/concealed
  current triggers cannot open; detached open is a development misuse, detached
  close is harmless. No temporary enabling or deferred retry.
- **Repeated/occupied requests:** duplicate open while opening/open is ignored;
  close while closed/closing is harmless. Open during this application's native
  closing transition or while another application menu/search owns the AppBar
  presentation is ignored, not queued. A parent automatic overflow is explicitly
  not another application menu: its supported native handoff is allowed. No
  post-dismiss replay. The ordinary trigger callback still runs for each valid
  activation; idempotence applies to presentation requests.
- **isOpen:** false until native popup content entry / UIKit willDisplay or
  edit-menu willPresent. Then true through native exit until matching disposal or
  dismissal completion; false on controller detach/reset. It is observed state,
  asynchronous across commit/event delivery, not synchronous Flutter overlay
  state, successful-request intent, focus, or settled animation progress. The
  native fallback wrapper and its descendant rows are one presentation; entering
  that wrapper makes isOpen true. Merely opening More does not.
- **Callbacks:** latest onOpen once on observed entry; latest onClose once on
  observed completion while association remains live. No pair for a request
  canceled/rejected before entry. Interruption after entry closes once. Owner
  disposal/controller replacement detaches old controller (false), invalidates
  commands/events and requests native dismissal, with no later callback into the
  retired association. Old native completion cannot close a newer configuration.
- **Authority:** row token must still be a current enabled member of the current
  association and owner on both native and Dart sides. Select latest callback
  once per native activation; native closeOnActivate=true consumes the activation
  path. Do not claim global arbitrary duplicate-event deduplication from an
  8-byte membership token alone. Current checkbox bool determines next value.
- **Update while open:** allow platform snapshot of labels/order/icons/check/
  theme. Current membership, enabled state and callbacks are authoritative even
  if decoration is old. Disable whole trigger, remove owner/row membership,
  clear rows, route concealment/search or reset invalidates affected actions;
  whole-trigger disable/clear/removal requests existing native dismissal.
  Re-enable, rebuild or changing theme never reopens an old request.
- **Visible ↔ overflow:** association/controller/native button ID and Dart State
  remain continuous; only the physical source selected at the next request
  differs. Do not move/re-present an already-open menu to chase the new slot.
  Keep its native source while attached. If that physical source loses its
  attachment, close through existing owner/layout teardown hooks and matching
  native completion; no automatic reopen on the bar. A bar-anchored presentation
  may finish while its logical trigger becomes visible if the bar/owner remain
  valid. Native fitting can update with real anchor bounds; Dart supplies no
  presentation coordinates or polling loop.

Native configuration identity is sufficient for UIKit completion matching and
request admission; existing presenter ownership/disposal is sufficient on
Android. Add no replay queue, presentation timer, navigation coordinator, command
acknowledgement or animation epoch. The additive request/event proposal remains
bounded in [the ADR amendment](menu-anchor-adr-proposal.md).

Existing abstractions inspected and reason for additions are recorded in
[the owning-file inventory](menu-anchor-assessment.md#what-already-exists-exact-additions).
Dart owns application intent/content/current callbacks; Natively owns association,
validation and delivery through existing commit/event owners; native components
own presentation and interaction. Existing ownership lacks only the declarative
association and one-shot request/observed lifecycle, not a second presentation
system. The platform requirement is an actual attached public presentation
source and native configuration-matched dismissal. Real-bar anchoring extends
source selection inside the existing AppBar owner; it does not transfer native
positioning to Dart.

## Exact proposed application examples

The complete icon and supported avatar widget classes are retained in
[the assessment examples](menu-anchor-assessment.md#working-shaped-proposed-examples-not-current-exported-apis).
Use TaskOptions(enabled: true, ...) or AccountOptions(enabled: true, ...) in
AppBar.actions. They are proposal examples, not currently exported APIs. The
avatar uses SizedBox.square → ClipOval → DecoratedBox/DecorationImage/AssetImage;
Natively does not currently export the illustrative Flutter Image widget.

This additional action demonstrates overflow intent explicitly; the same code
runs when visible or selected from native automatic overflow:

```dart
class ConditionalOptions extends StatelessWidget {
  const ConditionalOptions({
    super.key,
    required this.enabled,
    required this.allowOpening,
    required this.showCompleted,
    required this.onShowCompletedChanged,
  });

  final bool enabled;
  final bool allowOpening;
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
        const MenuItemButton(onPressed: null, child: Text('Export…')),
      ],
      builder: (context, controller, child) {
        return IconButton(
          tooltip: 'Task Options',
          onPressed: enabled
              ? () {
                  if (!allowOpening) return;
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
```

Set enabled=false to disable the **whole trigger**, regardless of enabled menu
rows. Set allowOpening=false while enabled=true to retain ordinary activation
that deliberately declines opening. A separate MenuItemButton.onPressed=null or
CheckboxMenuButton.onChanged=null disables that **row**. An ordinary
IconButton(onPressed:null, icon:...) without any MenuAnchor is also disabled and
cannot present a menu. No extension is added to its constructor.

Programmatic use supplies a State-owned final MenuController to MenuAnchor's
controller parameter and calls controller.open()/close() after attachment. It
uses the same eligibility/location table and does not require or synthesize a
tap. The pinned controller has no dispose/of/toggle API. No new enabled argument,
position argument, public overflow notification or fallback selector is proposed.

## Alternatives and precise limits

- **Keep direct overflow submenus:** native appearance/actions work, but automatic
  child opening bypasses conditional trigger intent and cannot supply the same
  controller lifecycle. Reject for this contract.
- **Keep flat edit fallback:** real imperative lifecycle, but missing visible
  checks/icons on tested touch arrangement. Reject for essential checked rows.
- **Use native primary activation below 17.4:** a legitimate native menu-bearing
  control, but not the requested independent callback/controller open contract.
  It would need an explicit different public decision; not selected.
- **Pin all actions / visible-only:** changes capacity/action availability and
  does not satisfy this task. Not selected; would require explicit reduction.
- **Require 17.4+ for everything:** still would not provide a hidden-button More
  anchor; also changes floor. Not selected as a shortcut.
- **Native wrapper fallback:** public native presentation, preserves features in
  current probe, extra menu step and native edit/context appearance. Selected
  pending approval and older-runtime acceptance. Exact pending check: on 16 and
  17.0–17.3, open without tap and from actual button/More; wrapper → checked/icon/
  disabled rows; selection once; cancellation/close/completion; native AX; no
  unrequested long-press/context action. If unavailable in authorized targets,
  report pending rather than create a device or use physical hardware.
- **Element size:** .large does not rescue the flat fallback. Preserve native
  implementation and leave public preference exposure separate; no new style
  parameter is required to resolve these two decisions.

Flutter API verified: reuse complete MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton/PopupMenuButton audit plus [surface delta](menu-anchor-surface.md).
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: native visuals/AX/placement/motion; restricted flat row
content/style/focus subset; observed async lifecycle; idempotent/occupied request
rules; disabled-trigger programmatic guard; real-bar anchoring when overflown;
UIKit native fallback wrapper step. No claim of full Flutter menu compatibility.

## Bounded implementation and regression gate

1. After approval, add the audited facade/declaration Elements and association to
   existing configured button/native ID. Remove all seven nativeMenu constructor
   extensions and incompatible null-enabled validation; retain native presenters.
2. Add only the proposed canonical one-shot request and native lifecycle event,
   capability/version validation and both transport/host tests. Recheck opcode
   against concurrent work. Use current association/config identity and tokens.
3. Extend existing AppBar owners: plain current callback overflow projections;
   existing actual View/button source or real parent bar; UIKit edit fallback
   wrapper delegate, guarded modern UIButton configuration and dismissal hooks.
   Reuse native row descriptor/selection guard. No new renderer or coordinator.
4. Preserve valid prior evidence/tests. Add independent Flutter conformance for
   admitted semantics; new production Dart/host acceptance must exercise the new
   callbacks and requests. Do not equate these native probes with integration.

| Regression | Dart/conformance/transport | Android production host | UIKit production host |
| --- | --- | --- | --- |
| Ordinary disabled | all constructors null callback, no menu enable override | pointer/D-pad/TalkBack inactive/disabled appearance | touch/key/AX inactive/disabled appearance |
| Icon + composed avatar | eligible terminal, State/native ID retention | actual button anchor, passive content | initial configured UIButton, fitting/identity |
| Conditional intent | current onPressed once; allowOpening=false no request | visible + plain AppCompat overflow | visible + plain native More UIAction |
| Rows | checked current bool; null row callbacks disabled | selected/check/disabled native input | primary and nested edit selected/check/disabled native AX/input |
| Programmatic | attached open/close; disabled/empty guard; no tap | actual View and real Toolbar | >=17.4 primary; 16+ edit on button/bar |
| Lifecycle | asynchronous state/dependencies; once callbacks; duplicate/rejected commands | content entry/disposal; Back/outside/selection | willPresent/display; interruption/matching completion; wrapper traversal |
| Updates | latest callbacks/token membership; remove/re-add; clear; controller replacement | snapshot plus current authority | snapshot plus current authority, including stale More actions |
| Placement | same association through compatible visible/overflow updates | native capacity; real anchor loss; narrow/RTL/text | native groups/More; bar bounds; source loss; narrow/RTL/text |
| Teardown | detach/reset invalidates queued request/event; retained State update | host removal/reload/restart native owner | native interaction removal, stale completion cannot affect replacement |
| Coexistence | current search/navigation owner eligibility | automatic overflow/search/theme changes | More/search/theme changes; no forced reopening |

Commit readiness: assessment/proposal only. Replacement and cross-runtime public
admission remain unapproved; no production tests rerun for documentation/probes.
Native probe input is not production Dart input; complete Phase 15 acceptance is
not claimed.

Final documentation, protected-file and artifact checks are in
[two-decisions-probe/checks.json](two-decisions-probe/checks.json). Exact primary
references, inspected native captures, failed alternatives and bounded
reproduction are in [the evidence report](two-decisions-probe/README.md#exact-primary-references-and-evidence-limits).

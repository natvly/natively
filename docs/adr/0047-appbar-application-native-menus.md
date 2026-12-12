# ADR-0047 — application-defined native AppBar menus

Status: **accepted scoped architecture; experimental implementation; runtime admission incomplete**.
Owner approval: 2026-11-03 Compose mapping/build amendment; 2026-11-04 **D1–D4** MenuAnchor amendment. Phase 15 remains open.

## Accepted initial availability amendment — 5 November 2026

The owner's attached request `3baed7b2-6d10-45c9-8cb1-afca9c0c67b2/Pasted text.txt`
explicitly approves “narrowing the initial iOS MenuAnchor/MenuController feature
availability to iOS 17.4 and later.” This supersedes this ADR's earlier mandatory
16–17.3 admission/execution gate for the initial scope, not the historical evidence.
Natively's minimum iOS remains16; Android's approved mapping is unchanged.

At initial availability approval the menu capability export reported3 on iOS17.4+
and0 below17.4. The approved S1–S3 styling amendment below advances admitted
hosts to capability4, preserving0 below17.4.
Known2 continues to admit flat AppBar declarations; known3 additionally admits
body anchors/hierarchy. Existing button/subtree/measurement prerequisites remain.
Applications use `MenuAnchor.isSupported(context)` before constructing MenuAnchor
and supply a meaningful alternative on unavailable hosts/runtimes. The approved
8 November amendment below replaces application inspection of the root snapshot.
It adds no capability service or ABI record.

### Accepted semantic availability query — 8 November 2026

The owner approved `static bool MenuAnchor.isSupported(BuildContext context)` as
an experimental **Natively extension**, absent from the pinned Flutter API.
The existing menu owner shares one base predicate between this read-only query
and declaration validation: Android or iOS17.4+, with known menu capability2–5.
Missing roots/snapshots, unsupported platforms, older iOS and unknown/missing menu
versions return false. The nearest native root wins. Bootstrap seeds the snapshot;
the query does not subscribe to capability changes or create native objects.

True establishes base flat-menu availability only. Existing body/hierarchy,
styling, destructive-command, trigger-hosting and composition prerequisites still
validate independently. It does not guarantee admission of an arbitrary menu.
Unsupported declarations still reject before controller attachment/publication.
The application owns its alternative; native presentation, interaction and
availability boundaries are unchanged. N1 remains pending and unimplemented.

[Exact bounded contract and validation](../tasks/native_menu_capability_query_2026-11-08/README.md).

An unavailable declaration is outside the admitted feature contract. Existing
capability validation rejects it before publication with an actionable unsupported
request diagnostic (COMPATIBILITY / ADR-0006); it does not construct inert rows,
discard actions or throw merely because a newer preferred API is absent. There
is no admitted16–17.3 fallback or no-op. A controller not attached to an admitted
anchor retains existing detached semantics: open/closeChildren are StateError;
close is harmless; isOpen is false. Failed materialisation cannot publish a
MENU_ACTIVE request. Native prevalidation rejects menu declarations/commands
when the host does not advertise the capability.

Remove the visible older-runtime edit-wrapper path. Direct callback-authorized
UIButton presentation remains17.4+; the separately approved automatic-More
wrapper remains on the real UINavigationBar and is not a visible-button fallback.
Ordinary button callbacks, disabled semantics and all fitting/lifecycle owners
remain unchanged. F1 stays rejected, F2 unapproved and N1 pending/unimplemented.

Actual16–17.3 execution is a tracked future admission requirement, not an initial
scope blocker or a passing check. See the prepared probe/environment follow-up
and current implementation evidence in the
[availability report](../tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/README.md).
UIKit hardware-keyboard and manual VoiceOver were unverified at that amendment.
The later owner confirmation recorded under S1–S3 accepts them as satisfactory,
without inventing per-case evidence. Full menu/Phase15 completion is not claimed.

The remaining older-runtime requirements below describe superseded decisions
unless explicitly marked as future follow-up. This amendment is authoritative.

Owner approval, 2026-11-04: **R1 approved** by the explicit reply “Approve R1”
to the [bounded lifecycle decision](../tasks/app_bar_native_menu_2026-11-03/implementation/rapid-reopen-2026-11-04/lifecycle-decision.md).
This permits a fresh same-button request during UIKit dismissal; it does not
approve F1/F2, a new public API, early close observation or request replay.

Owner decision, 2026-11-04 fitting follow-up: **F1 is rejected and closed**.
Do not introduce an intermediate edit menu or extra activation for simple visible
AppBar menu icons, or request approval for that trade-off again. The owner requires
callback-authorized direct application-menu opening and association-independent
idle appearance/identity. The [fitting report](../tasks/app_bar_native_menu_2026-11-03/implementation/trigger-fitting-2026-11-04/README.md)
is historical. The [content-only fitting correction](../tasks/app_bar_native_menu_2026-11-03/implementation/content-only-fitting-2026-11-04/README.md)
now reuses the existing native configuration/fitting owner on iOS26+: implicit
default/semantic-filled icon and live-avatar controls supply content while the
bar owns the contextual surface. Direct callback-controlled opening is preserved;
ordinary simple icons remain system bar items. Approved T1 extends this contextual policy to eligible
implicit filled-tonal controls in both slots, using one isolated toolbar background.
The [issue #26 amendment](0038-adaptive-native-icons.md#approved-amendment--hosted-iconbutton-colours-2026-11-27)
adds a system-item mapping for qualifying color-only overrides outside the
configured menu-anchor path.
Explicit factories, explicit sharing/groups and body fitting remain authoritative.
Parent grouping/leading changes reconfigure retained items through the existing
transaction; clearing restores contextual defaults. Matched native references and
actual26.4/27.0 input establish this bounded correction, not older-runtime admission.
[F2's common configured IconButton baseline](../tasks/app_bar_native_menu_2026-11-03/implementation/trigger-fitting-2026-11-04/ios-configured-button-alternative.md)
is a materially different **unapproved, unimplemented proposal**, not an accepted
mapping. The historical16–17.3 wrapper did not satisfy direct opening; the
5 November availability amendment removes it and defers older admission.

The [2026-11-05 commit-review resolution](../tasks/app_bar_native_menu_2026-11-03/implementation/commit-review-resolution-2026-11-05/README.md)
corrects protocol/provenance documentation without admitting that older mapping.
Its bounded public-API assessment found no established compliant16–17.3 replacement;
at that review the direct-opening/runtime gates remained unresolved. The later
owner-approved availability amendment above narrows initial admission; this report
itself did not approve a compatibility decision.

Owner approval, 2026-11-04: **R2 and T1 approved** in this chat in response to
[the bounded rapid/tonal decisions](../tasks/app_bar_native_menu_2026-11-03/implementation/rapid-tonal-2026-11-04/decisions.md).
The owner's R2 reply begins “Approve R2. Verify rapid A → B → A switching across
body and AppBar triggers”; it requires older dismissal completions to leave the
newer controller untouched, and forbids delays, retries and synthetic activation.
The T1 reply begins “Approve T1. Apply the correction consistently to eligible
ordinary and menu-associated filled-tonal AppBar buttons in leading and actions”;
it requires one native background and preserves explicit styling, body fitting,
live avatars and prior corrections. These explicit replies authorize the bounded
amendments; this ADR does not supply its own approval. F1 remains rejected, F2
unapproved, and Phase15 open.

The owner's next attached request begins “Accept the completed T1/R2 corrections
as the baseline” and explicitly accepts only those bounded fixes, not the entire
menu implementation or Phase15. Subsequent rapid-navigation and remaining menu
acceptance are tracked in the
[follow-up ledger](../tasks/app_bar_native_menu_2026-11-03/implementation/rapid-navigation-2026-11-04/README.md).
N1's separate navigation-readiness proposal remains pending at the owner's
explicit request; it is not part of this accepted menu baseline.

## Approval and authority

The owner approved the [Compose assessment amendment](../tasks/app_bar_native_menu_compose_assessment_2026-11-03/proposed-adr-amendment.md), including official Material3 **1.5.0-beta02**, compile SDK **37**, compatible Compose configuration, generated-project registration and narrow Counter Android build configuration changes. Counter directly compiles the shared Android host. Counter Dart and Xcode changes remain protected.

The owner's attachment `ed107c61-65c0-4cbd-a038-ff236b72f780/Pasted text.txt` explicitly says “Approve D1–D4 in the current ADR-0047 MenuAnchor amendment and implement the complete bounded MenuAnchor/MenuController slice on Android and iOS.” The [exact amendment](../tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-adr-proposal.md), [complete surface classification](../tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-surface.md) and [native mapping decisions](../tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/two-decisions.md) define the bounded contract. **D5 public preferredElementSize is not approved.**

The owner subsequently clarified removal of nativeMenu from **all ordinary button constructors/variants and internal button configuration**, with no deprecated/hidden compatibility API. This supersedes earlier proposals. The [superseded ADR](../tasks/app_bar_native_menu_2026-11-03/implementation/history/adr-before-menu-anchor.md) is historical provenance, not current authority. A self-authored proposal did not establish owner approval.

## Public decision

The accepted system-item restoration below admits callback-controlled iOS
AppBar IconButton on matched hosts. Its programmatic popover preserves the
real UIKit item established by the 29 November native-item correction.
The existing TextButton/TextButton.icon AppBar triggers, body controls and
Android paths retain their mappings.

`MenuAnchor` associates declarations with exactly one eligible existing AppBar or body button under approved E1–E4. Its ordinary callback decides whether to request opening. `IconButton`, `TextButton`, `TextButton.icon`, all IconButton variants and `Button` retain their previous contracts: **null onPressed means disabled**. Menu association never enables a button or bypasses its callback. Native long press cannot authorize unsolicited application-menu presentation.

The experimental bounded surface is:

- `MenuAnchor({key, controller, onOpen, onClose, required menuChildren, builder, child})` and exact `MenuAnchorChildBuilder(BuildContext, MenuController, Widget?)`.
- `MenuController()`; `isOpen`, `open()`, `close()`, `closeChildren()`, static `maybeOf` / `maybeIsOpenOf`, ordinary diagnostic identity. No invented dispose/toggle/of/Listenable API or position parameter.
- `MenuItemButton({key, onPressed, leadingIcon, closeOnActivate=true, child})`; enabled iff callback exists.
- `CheckboxMenuButton({key, required bool? value, required ValueChanged<bool?>? onChanged, closeOnActivate=true, required Widget? child})`; nonnull bool only; enabled iff callback exists.
- E1–E4 adds `SubmenuButton({key, leadingIcon, required menuChildren, required child})`; empty children disable the branch. See the approved extension below for the complete bounded classification.

Rows are direct Widget declarations, including recursive SubmenuButton under E1–E4, not arbitrary rendered subtrees or standalone controls. Labels must be nonempty plain Text. A MenuItemButton leading icon may use an existing supported Icon resource/direction/color; native owns sizing and accessible row naming. Unsupported explicit icon geometry/semantics/style fails clearly. Checkbox selection invokes the **latest** callback with the inverse of the **current** declaration value; application State owns checked state. Only closeOnActivate=true is admitted. No application groups, tristate, custom row controls, shortcuts or full MenuStyle/ButtonStyle. Every omitted baseline member is classified in the linked complete audit; omission alone is not a claim that no native mapping could exist.

[Current icon/avatar examples](../tasks/app_bar_native_menu_2026-11-03/proposed-api.md) use supported composition. A Flutter Image widget is not invented for avatars: existing SizedBox/ClipOval/DecoratedBox/Text or asset DecorationImage composition is available within its declared contract.

## Controller, identity and updates

An omitted controller is internally owned. An external controller has at most one attachment; replacement detaches the former, resets its observation and dismisses its old association. No dispose API. Key/type reconciliation preserves compatible State, declaration membership tokens and native button identity; new membership never revives retired row tokens. Menu rows have no LayoutNode or native View.

Opening/closing are imperative requests through the existing commit path, not active properties replayed on rebuild. Native entry/willDisplay produces isOpen=true/onOpen; matching native disposal/dismissal completion produces false/onClose, once using current callbacks while attached. Immediate reads after open/close may differ from Flutter's synchronous overlay state. Teardown detaches and resets without application lifecycle callbacks. Native configuration identity prevents an old completion from closing a newer presentation.

Duplicate requests during an active menu are idempotent. For a visible UIKit17.4+
UIButton, after matching `willEndFor`, a fresh explicit request for the same attached
association, native item and retained button may immediately attempt the existing
primary-action presentation. UIKit decides whether to accept it; no request is
retained or retried. A refused request leaves the old configuration authoritative.
If a new configuration is accepted before the old completion, `isOpen` remains
continuous, without an artificial onClose/onOpen pair; only the current
configuration can finish the presentation. A fresh request for another current visible UIButton owner may reach UIKit when
all retained presentations are closing modern-button presentations. Closing records
remain per-owner completion bookkeeping; at most one application menu is interactive.
A.isOpen may remain true through its exit while B.isOpen becomes true at B willDisplay.
Only each matching current configuration may close that controller; old A cannot
close B or newer A. An interactive menu still refuses another trigger. Detached,
disabled, removed, empty or unpublished anchors and search-held presentation remain
refused. Android and UIEditMenuInteraction admission remain unchanged. Detached
open is a development error; detached close is harmless. Disabled/removed/cleared
owners dismiss through native owners and cannot select stale actions.
closeChildren is an intentional attached-only no-op for flat declarations,
including UIKit's internal wrapper. For hierarchical declarations it throws
UnsupportedError under E1–E4; child-only native control has no admitted mapping.
close dismisses the whole presentation; root observations never report child navigation.

Native presentation may retain its open snapshot (labels, checks, icons and disabled decoration). There is no continuous Dart replay over native interaction. Native plus Dart selection checks require the current owner, publication, enabled trigger and continuously present enabled row; callback replacement resolves current intent once. Removal/disable never invokes an obsolete callback even when an old visual row remains. Reopening uses current declarations.

## Native mapping

| Runtime/source | Public native mapping and responsibility |
| --- | --- |
| Android visible trigger | Retained existing View; official Compose Material3 Expressive DropdownMenuPopup / DropdownMenuGroup / DropdownMenuItem / CheckableDropdownMenuItem. Existing AppBar owns one lazy passive ComposeView/presenter using existing View-tree lifecycle/saved-state owners. Public position provider adapts actual View bounds. |
| Android automatic overflow | Existing AppCompat plain action invokes current ordinary callback once. If requested, the same Compose presenter anchors to the actual attached Toolbar. Parent overflow does not set application isOpen. AppCompat and Expressive menus can differ visually. |
| UIKit visible >=17.4 | Initially configured retained UIButton, public performPrimaryAction(), temporary showsMenuAsPrimaryAction only during the authorized request; ordinary button callback preserved. Public configuration/willDisplay/willEnd hooks call super and observe matching completion. |
| UIKit visible 16–17.3 | Capability0: MenuAnchor/MenuController is unavailable in the initial feature scope. Applications choose a meaningful alternative before constructing it. The rejected extra-activation fallback is removed; older admission is a tracked follow-up. |
| UIKit overflow >=17.4 | Ordinary native More action invokes current callback once; requested application edit menu attaches to actual UINavigationBar, with the approved wrapper and extra native activation. No private More geometry or hidden anchor. Ordinary automatic overflow remains available below17.4 independently of MenuAnchor admission. |
| UIKit <16 / old host | Capability 0; facade is not admitted on that runtime. Explicit capability choice permits an application alternative. Do not silently drop actions or raise the app OS floor. Legacy host capability 1 is insufficient for this controller contract. |

Native components own rendering, intrinsic popup sizing, placement, insets/edge fitting, scrolling, selection/check affordances, dismissal, Back, focus, keyboard/AX interaction and motion. Dart structural layout does not own menu contents. No synthetic production input, custom menu renderer, second navigation coordinator, retry timer/queue or desired-state synchronization.

Android expressive theme uses public expressiveLightColorScheme/darkColorScheme from current native brightness. Omitted/cleared tint restores native LocalContentColor; UIKit restores native original image/default rendering. Existing explicit trigger styling remains supported. No forced shared platform visuals, native menu size override or D5 public size API. Native descriptor size support retained internally is not an ordinary-button property or admitted Dart API.

## Dependency and compatibility boundary

Android-host-only Material3 **1.5.0-beta02** resolves Compose **1.12.0**. Use compile SDK37, AGP9.1.1 built-in Kotlin, Compose compiler plugin2.4.0, JDK17 and Gradle9.3.1. Retain minSdk24/targetSdk36. Generated sources/dependencies and Counter direct-host compilation use the same configuration. No Dart Compose dependency or runtime substrate/layout ownership change.

[Completed official-source assessment](../tasks/app_bar_native_menu_compose_assessment_2026-11-03/README.md) establishes exact beta/experimental annotations and dependency findings. Ordinary Material3 DropdownMenu and an Expressive theme alone were not accepted as evidence of the newer component. Its **831,146-byte APK delta is probe evidence**, separate from actual integration costs.

## Internal transport and ownership

Current mutation framing is **ABI8**, not ABI5 as mistakenly written in the original amendment table. Opcode **0x10 MENU_ACTIVE** carries existing button ID u64 LE, positive signed-64-range owner u64 LE, active u8 0/1: exactly 17 payload bytes. Model `MenuActiveMutation` uses existing queueMutation/isCurrent, common codecs and event deferral. No new FFI entry point, view type or measurement record.

MenuAnchor projects the internal **menuAnchor** JSON string onto its associated retained native button: version2 or3, owner as exactly 16 lowercase hex digits, enabled ordinary trigger state, existing row descriptors (recursive children at3). This is owned by MenuAnchor, never accepted through Dart ordinary-button configuration. `nativeMenuSelect` remains exactly eight token bytes; `nativeMenuLifecycle` is exactly owner u64+bool u8. Native pre-effect validation rejects malformed owner/boolean/content. Lifecycle completion is not blocked by the ordinary user-action route gate. Selection remains gated. Known capability2 admits compatible flat AppBar menus; known3 adds body anchors/hierarchy. Missing, 0/1 and unknown versions reject rather than receive a silent fallback. Protocol3 is reported by current hosts (iOS16+), but does not establish older-runtime admission or resolve the direct-opening conflict.

Existing button/AppBar, native presenter, event dispatch, native publication, measurement, image resources and teardown owners are reused. New public declarations/controller provide application intent and association; they do not own native transient interaction. Full ownership/inventory, validation and failed evidence are in the [implementation report](../tasks/app_bar_native_menu_2026-11-03/implementation/README.md).

## Design guidance versus verified implementation

[Apple menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus) and [Material menus overview](https://m3.material.io/components/menus/overview) were read alongside public UIKit, pinned MDC1.14.0 and official Compose docs/source. Concise commands, recognizable icons/checks/disabled state and platform interaction inform the mapping. Guidance is not API availability: pinned Android Views does not supply the newer Expressive menu; Compose does. UIKit flat edit menus did not preserve needed checks/icons in the narrow probe; the native wrapper does. Full Flutter row widgets/grouping, custom focus policies and matching platform geometry are not inferred from illustrations. The linked assessment and native-reference ledger identify measured behavior separately from recommendations.

## Acceptance and remaining gate (historical; availability amendment supersedes older admission)

Use focused Flutter oracle, independent native references and actual Dart→production-host input as separate evidence. Preserve existing tests and failures. Current Android API36 and UIKit26.4 execution cannot establish older-runtime behavior. **Actual Natively application execution on iOS16–17.3 is mandatory before claiming cross-floor admission**, including visible/overflow wrapper, checks/icons/disabled rows, decline, dismissal and teardown. Deployment-target compile success and fallback execution on26.4 are insufficient. No installed authorized older runtime is currently available.

The [implementation report](../tasks/app_bar_native_menu_2026-11-03/implementation/README.md) gives completed checks, inspected captures, costs and remaining AX/runtime/reload gaps. Approval to implement is not acceptance. Phase15 remains open; no commit-readiness claim until the declared gates pass.

## Body anchors and native submenus — E1–E4 approved, 4 November 2026

The owner explicitly approved E1–E4 in the attached request beginning
“Approve E1–E4 in …/body-submenus-2026-11-04/proposed-amendment.md”. This is
approval for implementation, not acceptance. The [exact bounded amendment](../tasks/app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/proposed-amendment.md)
defines body anchor association, passive live body content, NATM/NATR23,
subtree capability2, menu capability3/recursive JSON3, and hierarchical
closeChildren rejection. ABI8 and existing mutation/events remain unchanged.
ADR-0045's AppBar-only scope is extended only as specified there. Existing
AppBar fitting/background/RTL and R1 ownership remain binding. F1/F2 are not
revived. Under the later 5 November availability amendment, older16–17.3
application input becomes a future admission requirement, outside the initial
17.4+ scope. Modern runtime checks cannot satisfy it. Phase15 stays open.

## Existing AppBar background policy correction — 4 November 2026

Menu association selects existing configured hosting; it must preserve ADR-0038
background ownership. On iOS26+, all resolved glass factories (9–12), including
explicit glass and clearGlass, own their UIButton background. Implicit contextual
toolbar icon/avatar content now resolves through the existing content-only policy
rather than selecting a standalone glass factory merely for menu hosting.
The existing item policy suppresses their redundant toolbar shared background
and isolates each item in a singleton group. Plain content and contextual filled
bar prominence keep their bar-owned backgrounds; decorative avatar content is
not a background-ownership signal. Menu association, updates and clearing do not
provide a second styling path. Native pressed feedback and native menu motion
remain intact. This repairs the incomplete existing factory classification;
there is no public API, ABI, layout, identity or ownership-boundary change.

[Failing-before regressions and actual iOS26.4/27.0 evidence](../tasks/app_bar_native_menu_2026-11-03/implementation/ios-background-2026-11-04/README.md).
This does not close the older-runtime, accessibility or overall menu acceptance
gates, and Phase15 remains open.

## Scoped Android coordinate correction and acceptance — 5 November 2026

The existing approved Compose presenter must receive the visible native View
frame in window coordinates. A control's internal text/content scrolling is not
anchor movement. The implementation now converts Android's root-relative global
visible rectangle using the root's window origin, preserving ancestor clipping
and the existing native position provider. No public API, ABI, presentation,
layout or interaction-ownership decision changes. Ordinary button, T1/R2,
background and glyph-contrast corrections remain the baseline.

The compact Toolbar's ordinary leading affordance is its navigation
ImageButton. Resolve that native view for its application menu. Hosted
buttons keep their hosted view anchors and visible trailing actions use
their own Toolbar item views. A trailing item rendered only in native
overflow keeps the existing Toolbar anchor.

[Consolidated remaining acceptance and positioning evidence](../tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/README.md)
records the failing-before coordinate test, matched independent native reference,
fresh application/assistive input, dynamic route-authority coverage and reused
evidence. Early rapid contacts reached Dart and were rejected by existing route
authority; no new navigation mechanism was added. The subsequent
[actual-input continuation](../tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md)
captures five fresh eligible cross-page requests before old dismissal completion,
including both navigation directions and AppBar/body icon/live-avatar switching.
Old completions leave the new presentation/controller intact. Matched Android
keyboard/submenu/Back/Escape input passes; UIKit Return/Escape driver delivery
does not establish hardware-keyboard behavior. Manual UIKit VoiceOver, actual
hardware-keyboard acceptance and older-runtime admission remain explicit. The
owner refuses providing/downloading older iOS; that runtime gate remains open. N1 is
pending and unimplemented; this does not complete Phase15 or full menu acceptance.

## Approved command-row styling amendment — 5 November 2026

The owner explicitly approved S1–S3 in the [exact bounded amendment](../tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/proposed-amendment.md), replying ‘Approve S1–S3’ to call_d44c12596ae243428897afd39df67267. This admits MenuItemButton.style, the six bounded Android projections and UIKit image tint with documented contextual no-ops, current enabled/disabled resolution, and matched-host menu capability/descriptor4. Existing presenters and lifecycle ownership remain. This does not approve N1 or close Phase15.

The owner also confirms manual keyboard and VoiceOver behavior worked satisfactorily. This is owner-confirmed acceptance, not newly collected automated evidence or inferred individual observations. The supplemental iPhone search/grouped-action and retained avatar-to-icon corrections remain required.

## Approved explicit destructive intent — 6 November 2026

The owner explicitly replied **“Approve DSTR1–DSTR3”** to
`call_3856d35af89642df9560c5a5d2778548` in this chat. The
[exact bounded amendment](../tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/proposed-amendment.md)
adds Natively-specific `MenuItemButton.destructive: bool = false`, UIKit's public
destructive action attribute, Android's enabled Material error-color fallback,
and descriptor/capability 5. Explicit colors, native disabled defaults, snapshots,
current callback authority, existing presenters and ownership remain as specified.
This is implementation authorization, not a claim of completed acceptance. Initial
iOS 17.4+ availability remains; F1 stays rejected, N1 stays pending/unimplemented,
and Phase 15 stays open.

## Accepted bounded flat action-sheet fallback — 8 November 2026

The owner explicitly approved native UIAlertController action-sheet presentation
for flat actions on iOS16–17.3. This supersedes the earlier unavailable-runtime
rule for **matched updated hosts only**; historical negative probes remain valid.
Modern iOS17.4+ UIMenu and Android are unchanged. N1 remains unimplemented.

Internal representation: reuse the current menu capability export; value6 means
**only** the iOS16–17.3 flat action-sheet mapping, not a superset of value5.
Modern hosts retain5; Android retains its established versions. Unknown versions
and6 on other runtime/platform combinations reject. No transport or wire-record
shape changes. Existing descriptor3 represents plain flat actions, descriptor5
adds destructive intent. Both native prevalidation and Dart admission require
flat MenuItemButton rows, plain labels, null style/image/checked/children and no
preferred element size. Disabled and destructive flags are preserved. No checked
or nested semantics are flattened. Existing body/button hosting requirements
remain independent.

The existing native presentation record retains UIAlertController and uses its
public presentation completion, action/cancel handlers and adaptive-dismissal
callbacks. Programmatic dismissal uses its completion. Lifecycle reports observed
presentation, never an open request. Current owner/token/enabled membership is
checked at selection; stale handlers cannot dispatch an old callback. Ordinary
button activation may decline opening; there is no synthetic activation, delayed
request, retry, navigation route or extra command queue. UIKit owns sheet/popover
layout, interaction, dismissal and accessibility. A visible retained button is
the popover source. Automatic overflow without a visible button is outside this
bounded older-runtime mapping and rejects rather than using a guessed rectangle.

The approved disposable public UIKit lifecycle probe must resolve callback order
before production presentation is added. It is evidence only, not an additional
framework lifecycle owner. Actual16–17.3 execution remains mandatory before that
runtime slice is claimed validated; an updated capability is not execution proof.

[Contract, evidence and current availability](../tasks/native_menu_capability_query_2026-11-08/FALLBACK_DECISION.md).

## Capability 3 system-item menu restoration — 2 December 2026

The owner approved a vertical UIKit popover anchored to the actual
UIBarButtonItem. This restores the MenuAnchor combinations admitted before the
29 November system-item correction. MenuAnchor and MenuController keep their
existing Dart API, callback authorization and descriptor semantics. UIKit owns
the toolbar item, popover placement and adaptation, presentation, dismissal,
native row input and submenu navigation. Natively projects the existing
declarations into a UIKit list. It uses a local UINavigationController for
submenus, without adding routes to the application navigation stack. A system More menu
uses the item's public menuRepresentation for the current label, image,
enabled/selected state and ordinary callback. Selection from More follows
the same MenuController path and native source-item placement.

The first activation exposes the authored rows directly. The list presents
leading symbols and supported tints, checked state, destructive emphasis,
disabled rows and their accessibility states. Native Back navigates submenus.
Native presentation completion observes opening. Native dismiss completion
observes closing for outside dismissal, controller requests and selection.
Each callback retains the existing owner and row membership checks. UIKit may
refuse a new modal presentation while the prior one is dismissing. Fresh
explicit requests use the current visible owner and UIKit availability. The
existing UIButton configuration and
overlapping completion handling continue for TextButton, body buttons and their
previously admitted overflow paths. Android's mappings are unchanged.

UIKit can expose a closing toolbar popover's transition coordinator to the
app navigator through an ancestor. An incoming route can be prepared during
that transition when the coordinator identifies the dismissing native toolbar
popover as its departing controller. The existing navigation
transaction reserves the route after normal validation and waits for UIKit's
dismissal completion before attaching or presenting it. A cancelled dismissal
uses the existing preparation rollback, and retirement invalidates the
continuation. Other transition guards and menu lifecycle events retain their
existing behavior.

The existing AppBar button capability advances to 3 on iOS. Menu capability 5
for iOS 17.4+ and capability 6 for iOS 16–17.3 retain their meanings and wire
descriptors. On capability 6 the same accepted flat declarations use the
existing native action sheet with the actual bar item as its popover source.
Earlier hosts receive neither the new system-item declaration nor composed
image association. No new opcode, event, or request queue is required.

The bounded artwork mapping below is part of the same approved compatibility
restoration. See [ADR-0038](0038-adaptive-native-icons.md) for glyph ownership.


### Native activation on system toolbar items

AppBar button capability 4 uses `UIBarButtonItem.menu` on iOS 17.4 and later.
UIKit owns activation, overflow placement, submenu navigation and dismissal.
The original item retains its identity and has no custom view. Natively uses
the existing `UIMenu` projection and validates action membership against the
current descriptor before delivering an action. The trigger's nonnull
`onPressed` declares that the item is enabled. UIKit opens the menu
without invoking that callback. Changes to the declaration can enable or
disable the item and replace its next menu snapshot.

UIKit exposes actions on this item and leaves root presentation state
unobservable through public API. `MenuController.isOpen` reads false.
`MenuAnchor.onOpen` and `onClose` receive no events. External
`MenuController.open()` and `close()` report an actionable
`UnsupportedError` while attached to this kind of trigger. Applications
that require callback authorization or external control can use
`TextButton.icon` in the AppBar or a supported body trigger. This also
applies when UIKit moves the system item into overflow.

Current Dart continues to accept capability 3 hosts with their existing
programmatic behavior. The iOS 16–17.3 flat action-sheet path, Android
menus and configured UIButton paths retain their established behavior.
The menu descriptor, action token and wire format are unchanged. No
menu presentation controller, auxiliary UIButton or application navigation
handoff is involved on capability 4.

### Declarative toolbar activation

`MenuAnchor.toolbar` is an additive Natively constructor for `AppBar.leading`
and `AppBar.actions`. The declaration supplies the trigger builder, an enabled
flag and its menu rows. The builder supplies the button, including its icon,
tooltip and style when applicable. It receives the framework's activation
callback and exposes no external controller or root lifecycle callbacks.

UIKit opens the real system item's menu directly on AppBar button capability 4.
On Android and admitted earlier iOS hosts the existing button activation event
requests the associated native menu once through the current native menu intent.
Menu presentation, dismissal, submenu navigation and selection remain native.
The existing row admission and availability checks apply, including the flat
action sheet on matched iOS 16–17.3 hosts and AppCompat's existing overflow
handling. Disabled triggers and empty menus cannot open. Reconfiguration uses
the existing retained item, descriptor and row identity and retirement rules.
The toolbar constructor is rejected outside a hosted AppBar button slot.

The ordinary MenuAnchor constructor and MenuController behavior are unchanged
on existing body and AppBar triggers. The declarative constructor does not
publish an inherited MenuController or an open-state observation. No change
to a native host, capability query, event type or wire descriptor is needed.

### Declarative toolbar builder

The toolbar constructor requires `builder(BuildContext, VoidCallback?)` as its
sole trigger declaration. Earlier experimental icon shorthand calls migrate to
an `IconButton` returned by the builder. Configure the trigger in its own
button constructor and pass the provided `onPressed` directly. The supplied callback
is null when `enabled` is false. An independent long-press action would
conflict with the menu trigger or keep a disabled trigger active, so the
builder path does not admit it.

The builder admits the existing `IconButton` family and the `TextButton`,
`FilledButton`, `OutlinedButton`, and `ElevatedButton` label families,
including their icon and tonal constructors. On Android it uses the existing
AppBar control projection and the selected button profile. AppCompat may show
its semantic representation in More. It does not replace the visible control
with an unstyled toolbar icon. The existing native menu intent and descriptor
carry activation and selection. An Android host must advertise the existing
label-button variant capability before receiving those profiles.

On iOS the established `IconButton` path retains the real system item and its
`UIBarButtonItem.menu`. A title-only TextButton that uses native toolbar
appearance can also use the real item. AppBar button capability 5 extends its
existing system-item properties with a plain `title` using the no-image tag.
The item owns title fitting, accessibility and menu presentation. Dart keeps
accepting capability 4 with its existing direct icon projection. An earlier
host cannot receive the title-only system-item properties.

On iOS 27.0, a stock item given both title and image displays its image and
omits its visible title. The detached artwork capture displays both at standard
size but cannot support an accessibility-sized title beyond its viewport
bound. The builder admits icon-only and plain title-only triggers on iOS.
Mixed content and label variants that require a configured button remain
outside this iOS contract. The ordinary controller-driven menu retains its
existing trigger mappings.

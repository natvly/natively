> D1–D4 approved by the owner on 2026-11-04; D5 excluded. The decision table below is historical proposal wording. Current normative implementation uses ABI8 framing (the ABI5 phrase was a documentation error), internal menuAnchor association property, and MenuAnchor-owned global membership tokens; no ordinary-button menu configuration survives. See the approval record in ADR-0047. Historical proposal text below is retained; acceptance is tracked separately.

# Proposed ADR-0047 amendment — native MenuAnchor composition

**Pending owner decisions. Assessment/documentation only. No replacement
implementation approval.** 2026-11-04. This is exact proposed decision text plus
the bounded implementation/protocol inventory. It does not edit or supersede the
accepted native dependency/mapping decision by itself. The selected fallback and
overflow mappings below incorporate the [two-decision follow-up](two-decisions.md)
and its independent native probes; older-runtime execution remains an acceptance
gate, not a claim inferred from API availability.

## Settled owner requirement (not a new approval question)

> Remove nativeMenu from IconButton, IconButton.filled, IconButton.filledTonal,
> IconButton.outlined, TextButton, TextButton.icon and Button. Ordinary buttons
> retain their existing contracts; null IconButton.onPressed is disabled. A menu
> association must not enable a disabled button, alter enabled appearance/focus,
> or activate it through pointer, keyboard, accessibility or a controller.
>
> Preserve the implemented native menu presenters, descriptor/selection authority,
> lifecycle owners, native evidence and valid coverage. Removal is settled, but
> the owner currently authorizes assessment/proposal documentation only; do not
> implement the replacement until the concrete contract is approved.

## Proposed public composition decision

> Prefer the bounded MenuAnchor/MenuController, MenuItemButton and
> CheckboxMenuButton composition in menu-anchor-surface.md over introducing
> NativeMenuButton as the sole replacement. These are experimental native AppBar
> facades only after approval and passing conformance/native acceptance, not full
> Flutter menu implementations. Public signatures and all baseline parameter/
> property classifications are fixed by that document. No public nativeMenu
> parameter, custom menu renderer, arbitrary menu-row widget rendering or new
> navigation coordination is introduced.
>
> MenuAnchor is transparent to existing AppBar slot/button hosting. It attaches
> to exactly one eligible existing button Element/native ID. The button retains
> its ordinary onPressed event and disabled behavior. Pointer, keyboard and
> accessibility primary activation invoke that callback; only application intent
> expressed through MenuController requests opens/closes the application menu,
> whether the logical trigger is visible or in automatic overflow.
> Native long-press/context-menu configurations must not bypass this authority.
>
> MenuAnchor owns an omitted internal controller and detaches an external one on
> replacement/removal. The pinned API has no dispose(). There is at most one live
> attachment. Compatible updates preserve normal State/native identity. Restricted
> row declaration Elements use existing updateChildren/key/type semantics and the
> existing continuous-membership token authority. There is no row native View or
> LayoutNode and no second reconciliation algorithm.
>
> MenuItemButton accepts a current nullable callback, plain nonempty Text label
> and supported leading Icon resource/color only. CheckboxMenuButton accepts
> current nonnull bool state and a required nullable ValueChanged<bool?> callback;
> null callback disables. Selection computes the next value from the current
> declaration, not a displayed snapshot. Application State owns changes. Native
> checked-menu affordances replace Flutter checkbox drawing. closeOnActivate=true
> is admitted; false is not. Flat rows only; no application grouping/submenus,
> mixed state, arbitrary leading controls, shortcuts or row focus/style facade.
>
> Existing native snapshots are allowed during presentation. Removed/disabled
> items and disabled/removed owners cannot invoke callbacks. Continuous callback
> replacement resolves the latest action once. Clearing membership invalidates
> old tokens; removing and re-adding the same key cannot revive an old action.
>
> Explicit existing trigger styling and resource tint retain their approved
> mappings. Omitted/cleared values restore native defaults. MenuStyle and full
> row ButtonStyle are not admitted. Preserve the native preferredElementSize
> implementation, but do not invent a Flutter property for it; its replacement
> public exposure/deferral is a separate explicit decision below.

## Native ownership and lifecycle decision

> Android visible menus continue to use official Compose Material3 1.5.0-beta02
> Expressive DropdownMenuPopup/DropdownMenuGroup/checkable items, anchored to the
> existing View through the official position provider. AppBar owns the existing
> passive ComposeView/presenter. Native components own sizing, placement/insets,
> focus, Back/outside dismissal, animation and accessibility. Observe popup content
> entry/disposal using public Compose lifecycle, not expanded request state alone.
>
> UIKit controller anchors select the existing configured UIButton path at initial
> mount, including a simple icon; composed avatar content retains its current
> hosting. Do not replace buttons at opening, retrieve a private bar-item view,
> or synthesize touch/accessibility input. On iOS 17.4+, use public
> performPrimaryAction with current menu configuration and a temporary primary-menu
> flag, restoring ordinary activation immediately afterward. Use the existing
> UIButton subclass's public configuration/willDisplay/willEnd hooks, calling
> super, and matching native configuration/animator completion. UIKit retains all
> presentation/interaction ownership. Refuse unsolicited menu configurations
> outside an authorized controller request. Validate actual keyboard/AX/long-press
> behavior before admitting this mapping.
>
> For visible triggers on iOS 16–17.3, use public UIEditMenuInteraction on
> the actual configured UIButton. Present one non-inline native UIMenu wrapper,
> titled from the trigger's existing semantic/overflow label, containing the
> application rows. The extra native activation is an explicit deviation. Flat
> and displayInline edit menus did not preserve visible checks/icons in the
> probe; the non-inline submenu did. Do not force preferredElementSize to repair
> this. Use dismissMenu and public willPresent/willDismiss animator completion.
> Refuse unsolicited configurations outside a current controller request.
>
> Automatic overflow remains native and represents a MenuAnchor trigger as one
> ordinary enabled/disabled action, not its application rows. Selection invokes
> current ordinary onPressed once; application code may decline to open. Parent
> overflow never sets this controller's isOpen or fires its lifecycle callbacks.
> If requested, Android presents the existing Expressive popup from the real
> attached Toolbar; UIKit presents the edit-menu wrapper from the real attached
> UINavigationBar. Use the actual bar bounds/public native position APIs, not
> hidden synthetic anchors or private More-button geometry. UIKit's public
> presentEditMenu dismisses active menus; AppCompat plain item activation closes
> its parent. Neither mapping requires a dismissal-completion queue or timer.
>
> Controller commands are imperative requests through the existing commit path,
> not replayable active properties. isOpen reports the latest observed native
> presentation, true from native entry/willDisplay through exit, false after
> disposal/matching completion or controller detachment. onOpen/onClose follow
> those observations once using latest callbacks while mounted. No fabricated
> lifecycle for a rejected/canceled-before-entry request. Immediate post-request
> reads can differ from Flutter's synchronous overlay state.
>
> Duplicate open while opening/open and close while closing/closed are idempotent.
> Open during closing/another application menu or search presentation does not
> enqueue or replay a future presentation. Native parent overflow is an allowed
> handoff, not another application menu. Unattached open is a development error;
> detached close is harmless. Disabled, empty, search-covered or removed owners
> cannot open. A current overflow action may open from its real attached parent
> AppBar; no surviving bar can authorize a removed logical trigger. Disable/remove/clear/reset invalidates authority and uses
> existing native dismissal/disposal; re-enable/rebuild never reopens stale intent.
> No custom animation timing, optimistic isOpen, focus inference, replay queue,
> desired-state synchronization or second navigation coordinator is permitted.

These timing/repeated-request/disabled-trigger restrictions are intentional
deviations from the pinned Flutter contract and require explicit approval.

## Exact additive protocol proposal (requires approval)

Reuse existing native-menu capability query and canonical MutationBatch framing.
No new FFI entry point, transport, native view type or measurement payload record.

| Surface | Proposed exact addition / preservation |
| --- | --- |
| Capability | appBarMenuVersion=2 means version-2 descriptor + imperative/lifecycle support. Android approved runtime reports 2 after implementation/acceptance. UIKit reports 2 at the supported floor only after both preferred and edit-wrapper paths pass their declared runtime acceptance; version 1 remains the earlier primary-only contract, not an acceptable silent facade fallback. An absent query is 0. Dart never sends new opcodes to 0/1 hosts. |
| Model | `MenuActiveMutation({required NativeNodeId id, required int owner, required bool active})`, exported by natively_native_model. id is the existing button ID; owner is its current association identity. Despite the name, this is a one-shot request, not durable active state. |
| Wire | Reserve opcode 0x10 MENU_ACTIVE (currently unused; recheck before implementation). Existing ABI-5 framing unchanged. Payload after opcode: buttonId u64 LE, association owner u64 LE, active u8 (0 or 1), exactly 17 bytes. Both FFI/Dev transports consume the same canonical command. Unknown opcode/capability/malformed boolean must not partially apply. |
| Descriptor | Internal JSON version=2 adds owner as a 16-character lowercase hexadecimal nonzero positive signed-64-range association identity. Existing row token/label/icon/tint/enabled/checked representation reused. Ordinary button enabled/onPressed stays independent. No version-1 null-onPressed validation for version 2. Legacy descriptor support remains until task-owned callers migrate; not a second menu system. |
| Selection event | Preserve nativeMenuSelect with exactly 8-byte LE token. Use the existing button-scoped token authority; token allocation never restarts/reuses while that button is live. New association clears membership maps without resetting the counter. Latest membership and callback remain authoritative. |
| Lifecycle event | nativeMenuLifecycle, payload owner u64 LE + open u8 (0/1), exactly 9 bytes. Native event targets the same button ID. Validate owner, route/publication/attachment and payload; latest live controller receives observation. Native configuration identity rejects old completion locally; do not add an animation epoch protocol. |
| Scheduling | Existing root.queueMutation/isCurrent checks and normal event deferral/commit. A stale uncommitted request is discarded. Hosts validate owner/association/enabled, attached eligible trigger-or-real-bar source, current publication and search concealment again before acting. No second command queue, acknowledgements, retry or after-dismiss replay. |
| Reset | Existing native owner reset disposes presenter/observers and invalidates associations; existing Dart reset detaches controllers and memberships. No callbacks into retired owners. |

Files: `natively_native_model/lib/src/mutation.dart` and export;
`natively_ffi/lib/src/wire/{protocol,encoder,decoder}.dart`; fake-host support and
wire tests; `native_control.dart` mutation target; existing Android/iOS command
decoder/validation/apply paths and event registration allowlists; existing optional
menu capability implementations and layout measurement context. Header comments/
normative FFI documentation must describe the additive opcode/event. Recheck opcode
availability against concurrent work immediately before implementation.

## Admission boundaries that must be decided before replacement implementation

### D1 — public subset and native semantics

Approve the exact seven-parameter MenuAnchor, five-parameter MenuItemButton,
five-parameter CheckboxMenuButton and controller members in menu-anchor-surface.md,
including the explicit restrictions, native visuals/AX/focus/motion, async
observation and repeated-request rules. This is a bounded compatibility promise,
not full MenuAnchor or Flutter row subtype parity. Rejecting full MenuStyle/row
rendering does not reject the requested composition direction.

### D2 — UIKit configured control and additive protocol

Approve initial configured UIButton hosting for simple MenuAnchor icons plus the
protocol above. Reuse existing native measurement; verify fitting and native
identity rather than assume the system glyph bar item and configured button are
interchangeable. No new dependency/build change is required beyond the already
approved Compose integration.

### D3 — selected earlier-iOS native fallback; acceptance gate

Approve UIEditMenuInteraction plus one non-inline native wrapper UIMenu on the
retained actual UIButton for iOS 16–17.3. It supports a public no-tap imperative
opener, public dismissal and observed lifecycle without synthetic input. The
wrapper adds an extra native activation before application rows; native edit/
context appearance, placement and accessibility remain UIKit-owned. The wrapper
and descendants count as one controller presentation from willPresent through
matching dismissal completion. closeChildren remains an intentional no-op for
the admitted flat application hierarchy; it does not navigate back out of this
internal UIKit wrapper. close dismisses the whole presentation.

API availability and target-16 compilation are verified. Actual touch selection,
checks/icons/disabled rows, native AX and More handoff passed on iOS 26.4. **The
same checks on iOS 16–17.3 remain required before cross-floor public admission.**
No older runtime is installed in the authorized simulator set. Do not treat this
proposal as acceptance, create a device, use a physical device, silently raise
the floor, throw solely for OS availability, or no-op essential actions.

If those runtime checks fail an essential semantic, stop admission and return
the exact failure for a decision. The previously proposed visible-only/newer-OS
scope reduction and native-primary replacement are not selected. Element-size
preference is not required for the fallback and stays separate.

### D4 — selected callback-controlled automatic overflow

Approve plain current trigger callbacks in AppCompat automatic overflow and
UIKit More, then controller presentation from the real Toolbar/navigation bar
when the button itself is not visibly attached. Current label/icon projection,
enabled state and native grouping/capacity remain; avatar assets have a semantic
text overflow representation unless the existing native icon projection supplies
an image. Require the existing nonempty semantic trigger/overflow label. No new
public title, position or overflow property is introduced.

Native AppCompat parent and Expressive child may differ visually. UIKit overflow
uses More → native edit wrapper → application rows, including on newer runtimes;
placement is relative to the real bar, not a promised private More-button rect.
The independent native probes verify callback decline, attached real-bar
presentation and native selection. The new production Dart path and transitions
remain acceptance work after approval. No direct nested overflow projection may
bypass the trigger callback. Parent overflow never implies controller isOpen.

Keep association/controller/button ID and compatible State through visible/
overflow changes. Pick the current actual source at the next open; never
re-present to chase capacity. If the active physical source detaches, use
existing host attachment/layout teardown to dismiss and match completion; no
automatic reopen. An attached bar-anchored menu may finish if its trigger becomes
visible while logical authority remains current. Programmatic hidden-trigger
open uses the same real-bar path without manufacturing a native overflow tap.


### D5 — previous explicit menu preference

Decide whether the pre-admission NativeMenu.iosPreferredElementSize public
preference is deferred from the minimum Flutter-shaped facade or retained through
a separately named/audited Natively extension. Preserve its native implementation
either way. The minimum proposed signatures do not expose it and do not pretend
full MenuStyle maps to it. No unapproved convenience parameter is added.

## Approval provenance text to insert when the decision is actually approved

> The 2026-11-03 owner message approved scoped native menu implementation,
> Compose/build adoption, AppCompat automatic overflow and UIKit mapping. The
> exact null-callback exception in the authored ADR was not separately affirmed
> in recoverable owner wording. On 2026-11-04 the owner explicitly rejected
> nativeMenu on all ordinary buttons and settled preservation of null-callback
> disabled semantics. NativeMenuButton was not approved. The owner then requested
> the concrete MenuAnchor/MenuController assessment before choosing a replacement.
> This report is not self-approval. Record the actual subsequent owner wording,
> approved D1–D4 decisions (D5 is separate) and remaining exclusions here before implementation.

## Consolidated platform/runtime mapping

| Runtime/location | Native controller source and presentation | Admission evidence required |
| --- | --- | --- |
| Android API 24+, visible | retained actual View → existing official Compose Expressive menu | existing native evidence + new facade lifecycle/input |
| Android API 24+, overflow | plain current AppCompat trigger callback → real Toolbar → Expressive menu | API-36 native handoff verified; production/floor regression |
| iOS 17.4+, visible | configured UIButton → public performPrimaryAction/current UIMenu | existing 26.4 controller probe + new facade/AX input |
| iOS 16–17.3, visible | actual configured UIButton → public edit interaction/non-inline native wrapper | target-16 compile + 26.4 probe; actual 16–17.3 execution still required |
| iOS 16+, More | plain current native UIAction → real UINavigationBar → edit wrapper | 26.4 touch/selection/decline verified; production and older-runtime tests |

Exact examples, lifecycle/authority rules, alternatives, platform differences and
focused regression matrix: [consolidated decision](two-decisions.md). Full pinned
API classifications: [surface](menu-anchor-surface.md). Approval sought is for
D1–D4 as bounded above, including asynchronous observations, native wrapper and
bar anchor differences, configured UIButton profile, one-shot protocol and
older-runtime admission gate. D5 public styling exposure stays separate. This is
not full Flutter MenuAnchor compatibility or permission to drop older actions.

## Acceptance and commit readiness

Use the focused matrix in menu-anchor-assessment.md, preserving earlier valid
native references/application evidence and the original failed/incompatible
assertions as historical evidence. Add pinned Flutter conformance for all admitted
semantics; add both transport/native lifecycle tests; then actual Dart/production
host flows for icon/avatar, current callbacks, identity, clearing/reset,
accessibility/input, native geometry/themes and the approved runtime/overflow
outcome. Existing screenshots/probe logs cannot certify a new facade.

Current verdict: **assessment/proposal ready; replacement implementation and
public admission not approved; complete slice not commit-ready. Phase 15 open.**
No production source, protected example, Xcode project, dependency, staging,
commit or push is part of this amendment preparation.

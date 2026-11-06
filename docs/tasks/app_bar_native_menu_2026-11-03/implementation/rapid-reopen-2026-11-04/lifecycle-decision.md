# R1 — explicit reopening during UIKit dismissal (approved)

4 November 2026. Owner explicitly replied **“Approve R1”** to the approval request
for this document. The inventory below is authorized; runtime acceptance remains
separate from approval. Pre-approval evidence below remains labelled as such.
F1 remains rejected; no intermediate menu, extra activation, new public API,
static avatar projection or styling change is proposed.

## Confirmed defect

The retained iOS presenter rejects every opening while `menuPresentations` is
nonempty (`NativelyIosHost.setMenuActive`). Its entry survives until the old
UIButton context-menu animator completion. Actual short-tap input can reach the
ordinary callback, Dart's `MenuController.open`, and the native command during
that interval, then be discarded by this blanket check.

Matched independent UIKit uses the same public callback-controlled UIButton
mapping, labels, checked/disabled rows, contextual icon/avatar fitting, toolbar,
light theme and iOS26.4 runtime. Its callback defers opening one main-queue turn
(to avoid comparing only synchronous UIKit input with Dart command delivery).
It accepts icon/avatar openings 44/47ms after `willEndFor`; older completions
arrive 1.10s after `willEndFor`. The new menu is already displayed, and native
configuration identity distinguishes the old completion. iOS27.0 synchronous
reference corroborates overlap; it is not the matched deferred26.4 comparison.

The actual Natively26.4 recorded-before trace contains icon `willEnd` at
1793801929.956364, input at .988804, command at 1793801930.006397, rejected with
one retained presentation; completion only at 1793801931.162594. Thus this is a
framework rejection of received intent, not merely a consumed native tap.
No lost activation **after** the matching completion was reproduced: four short
open/outside-dismiss cycles per icon/avatar passed; next inputs occurred about
224ms after completion. That test does not establish sub-224ms timing.

Double taps at an overlapping native menu/anchor can select a row with the first
touch and activate the button with the second. Event traces distinguish selection,
received button input and consumed contacts; not every rapid contact becomes an
ordinary callback. No promise that all transition contacts activate is proposed.

## Exact bounded amendment to ADR-0047

Replace the blanket sentence “Open while closing ... is refused” with:

> Duplicate opening requests during an active application menu remain idempotent.
> For a visible UIKit17.4+ UIButton, after UIKit announces `willEndFor` for the
> current configuration, a fresh explicit `open()` request for the same attached
> association and same retained native button may immediately attempt the existing
> public primary-action presentation again. UIKit decides whether to accept it.
> No request is retained or retried. Requests for another owner/button, detached,
> disabled, removed, empty or unpublished anchors, and requests while search owns
> presentation remain refused. Android and the UIEditMenuInteraction paths retain
> their existing admission behavior.

Preserve completion-based controller observation:

> `isOpen` stays true through dismissal until the matching current completion.
> If a new native configuration is accepted before the older completion, activity
> is continuous: no artificial false/true pair and no extra onClose/onOpen pair.
> Only the current native configuration can finish the retained presentation.
> A refused new request leaves the old configuration/completion authoritative.
> Closing/removal/disable still dismiss through the native owner. Teardown resets
> detached controllers without lifecycle callbacks.

This changes admission during UIKit closing; it does not change Dart signatures,
ABI, dependencies, native drawing or animation ownership. It requires owner
approval because the accepted ADR explicitly refuses opening while closing.

## Minimum existing-owner implementation inventory

- `NativelyMeasurementHost.swift`: add dismissal-start observation beside existing
  `menuConfigured`, `menuDisplayed`, `menuEnded` hooks. Call UIKit super first.
  Keep the completion hook unchanged; do not derive availability from focus,
  elapsed time, `isHeld`, or animation duration.
- `NativelyIosHost.configureMenuAnchor`: matching dismissal-start marks the
  existing presentation's `closing` flag. Accepted replacement configuration
  updates its existing identity and clears closing. Old completion is already
  rejected by the configuration identity check.
- `NativelyIosHost.setMenuActive`: narrowly permit the current presentation to be
  reused for a new explicit request only with matching owner, native item/button,
  visible modern UIButton and the sole active association in native dismissal.
  Apply all current publication, enabled, current descriptor and search checks.
  A refusal must leave the prior configuration and closing state intact.
- No new class, coordinator, replay rule, timer, command, queue, renderer or
  platform-neutral mutation. No ordinary-button menu configuration is restored.
- Public docs: clarify this conditional admission and continuous observation;
  retain complete existing pinned Flutter API classification.

Existing abstractions inspected:
- Dart `_MenuAnchorScopeElement._request/_observe` and MenuController attachment.
- Native `NativelyMenuPresentation`, current descriptor, action validation,
  `configureMenuAnchor`, `setMenuActive`, `observeMenu`, `finishMenu`.
- `NativelyConfiguredButton` public UIButton hooks and existing retained fitting.
- Android `NativelyAppBarMenu` popup composition/disposal owner (unchanged).

Reason a new abstraction is necessary: none.

Ownership analysis:
- Dart owns explicit intent, current callbacks, row membership and application State.
- Natively owns association validity, retained identity and faithful native observation.
- UIKit owns acceptance, presentation, interaction, dismissal and animation completion.
Platform requirement being satisfied: UIKit can accept fresh explicit activation
before an older exit animation completion. Why existing ownership is insufficient:
the blanket admission check mistakes an animation bookkeeping lifetime for native
input availability. Extend the existing owner rather than creating another one.

## Required regression gate after approval

1. Deterministic public-hook tests: willEnd marks only its matching configuration;
   an explicit new accepted configuration survives an older completion; refused
   requests retain prior authority; duplicate/live-open requests remain idempotent.
2. Same-owner versus another owner; disabled/removed/unpublished/search-held
   anchors; replacement native item; teardown and delayed callbacks.
3. Observed state stays continuous through accepted overlap; final matching
   completion emits false once using current callbacks; teardown emits none.
4. Actual short icon/avatar taps, outside dismissal, selection, controller close,
   repeated opening and native reference on26.4/27.0. Record callbacks/commands/
   configuration identities separately from contact attempts. No fixed wait hiding
   the confirmed transition window.
5. Reuse fitting/background/live-State baselines and inspect fresh transition
   frames; actual native identity and ordinary null-disabled behavior remain.

## Official contract references

Apple's [willEndFor delegate documentation](https://developer.apple.com/documentation/uikit/uicontextmenuinteractiondelegate/contextmenuinteraction(_:willendfor:animator:))
identifies the menu-end notification; [UIControl's override](https://developer.apple.com/documentation/uikit/uicontrol/contextmenuinteraction(_:willendfor:animator:))
is the public UIButton integration boundary. [addCompletion](https://developer.apple.com/documentation/uikit/uicontextmenuinteractionanimating/addcompletion(_:))
is an animation completion hook. The documentation does not promise rapid reopening
at a specified millisecond offset: actual matched native execution supplies that
evidence. No proprietary internals or private APIs were inspected.

Flutter API verified: reuse the complete MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton/IconButton audit in `../../api-compatibility-review-2026-11-04/menu-anchor-surface.md`.
Flutter baseline:3.47.2/Dart3.13.2, framework d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: native asynchronous observation and platform-specific
request admission; no synchronous Flutter overlay-state or full MenuAnchor claim.

## Disposable feasibility evidence (not implemented Natively support)

A task-owned generated SDK copy, outside the repository, reuses the existing
presentation object after matching `willEnd`, retaining completion observations.
The eight-cycle short-input run received three rapid avatar callbacks during old
dismissal; all three reached a new native configuration/display before old
completion. Example: old willEnd1793802227.728090; callback .769877; command .787117;
new display .812970; old completion1793802228.883543; final current completion
1793802231.016415. Old completion did not emit onClose. The eventual current
completion emitted onClose once. Icon contact pairs in that run were consumed by
UIKit before an ordinary callback; this is **not** claimed as a corrected rapid
icon-input pass. The recorded-before icon run did receive a callback and reject it.
The narrow production regression gate above still applies after approval.

[Trial avatar film](evidence/disposable-trial-avatar.mp4),
[recorded-before film](evidence/application-before.mp4),
[received-before events](evidence/received-before.log),
[trial native events](evidence/retained-disposable-trial.log),
[trial Dart events](evidence/trial-dart.log),
[independent deferred-reference events](evidence/reference-deferred26.log).
Films show actual native controls, not generated mockups. Trial source is retained
as `trial-retained.rb`; it is a disposable feasibility patch, not final production
code. The stricter retained item/button/modern visibility checks in the proposed
inventory must be present in production. At this pre-approval trial stage, no
patch had been applied to repository native hosts. Following explicit R1 approval,
the bounded production implementation and its regression results are recorded in
[the implementation report](README.md); this trial remains historical evidence.

An earlier disposable variation retired the owner at willEnd. It is not selected:
it changes onClose/isOpen timing unnecessarily. Its exploratory green test had no
assertion that every rapid contact reopened; it is not passing defect acceptance.

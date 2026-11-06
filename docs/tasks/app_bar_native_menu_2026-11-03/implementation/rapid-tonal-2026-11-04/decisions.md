# Bounded corrections — R2 and T1 approved

4 November 2026. Owner approval was received in this chat for R2 (“Approve R2”) and T1 (“Approve T1”), with the verification requirements recorded in ADR-0047. Implementation and acceptance are tracked separately; probe evidence is not production acceptance. F1 remains rejected and F2 remains unapproved.

## R2: fresh explicit requests across retained UIKit button owners during dismissal

### Confirmed failure and native alternative

The unchanged current Counter source was run in its existing application, and a byte-identical task-owned copy was built with diagnostic-only SDK logging. Its body callbacks unconditionally call `MenuController.open()`; they do not toggle from `isOpen`.

The valid iOS26.4 diagnostic run records native input for body text button118 at1793823874.168035, its Dart callback at.168636, controller request at.168986, and native command at.175361. Body icon117 had announced willEnd at.122169, but its completion arrived only1793823875.325397. The command is refused by `setMenuActive` because the dictionary still contains117. No native configuration request is made for118. Four such cross-button requests were refused in this run. This is distinct from a contact consumed by an active popup before a button callback.

The independent public-UIKit reference, using callback-controlled opening deferred one main-queue turn, accepts body0→body1 at1793823607.752204 after body0 willEnd at.702587, displays body1 at.760138, and completes body0 only1793823609.306951. The next body1→body0 request is also accepted before body1 completion. There is no application retry, timer or recorded-intent replay.

### Exact amendment

Replace ADR-0047/R1's refusal of *another owner/button during closing* with:

> On UIKit17.4+ visible configured UIButton anchors, a fresh explicit opening may reach the existing public primary-action presenter when every retained application-menu presentation is closing and uses that modern UIButton path. A still-active application menu continues to refuse another trigger. The requested association must be current, published, enabled, nonempty, visible and available under the existing search/navigation checks. Existing same-button reuse additionally requires the same owner, item, source and retained native button. UIKit decides acceptance; Natively never retains, retries or replays a refused request.
>
> Closing presentations may remain as completion bookkeeping while one new application menu is active. Each association retains its own observation until its matching completion. Thus A.isOpen may remain true through A's exit while B.isOpen becomes true at B's willDisplay. This is native asynchronous observation, not two interactive application menus. A's completion cannot close B or a newer A configuration. Reopening the same association remains continuous under R1. Removed/replaced/disabled associations cannot regain callback authority. Teardown emits no application lifecycle callbacks.
>
> The UIEditMenuInteraction and Android paths retain their admission contracts.

The existing `closing` flag is set by dismissal requests and matching UIKit willEnd; this proposal preserves that owner and its meaning. A fresh request may be refused by UIKit before it supplies a configuration. No promise that every transition contact reaches a button is added.

### Exact implementation inventory

- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`, `setMenuActive`: replace the global dictionary-empty/count-one guards with the bounded check that all retained presentations are closing modern-button presentations; retain all target validity and same-association identity checks. Reuse `NativelyMenuPresentation`, its configuration identity, closures and completion-based `finishMenu` unchanged.
- `NavigationPageTests.swift`: deterministic tests with independently supplied public configurations/held animators: A→B→A, old completion order, active duplicate/refusal, refused native configuration, replacement/removal, disabled/search/publication guards and teardown. Preserve R1 assertions.
- Existing application fixture/driver: body icon/text/live-avatar and AppBar leading/actions, cross-slot switches, current row/callback counts, submenu, decline, disabled and removal. Real input and independent reference on approved26.4/27.0 targets.
- ADR-0047 and current controller docs: record per-association asynchronous observation during overlap; no Dart signature, ABI, dependency or menu-rendering change.

Existing abstractions inspected:
- `_MenuAnchorScopeElement._request/_observe`, MenuController attachment, current row tokens.
- `NativelyConfiguredButton` public configuration/display/end hooks.
- `NativelyMenuPresentation`, `configureMenuAnchor`, `setMenuActive`, `observeMenu`, `dismissMenuPresentation`, `finishMenu`, selection validation and publication/search availability.
- Existing Android Compose presenter/disposal owner (unchanged).

Reason a new abstraction is necessary: none.

Ownership analysis:
- Dart owns current application intent/content/callbacks and checked State.
- Natively owns current association, native identity, validity and per-configuration observation.
- UIKit owns accepting a fresh request, rendering, placement, interaction, animation and completion.
Platform requirement being satisfied: public UIKit accepts another button before the older exit completion. Why existing ownership is insufficient: a global bookkeeping lifetime currently blocks received application intent despite native availability.

Approval is required by AGENTS.md's native interaction ownership/public compatibility gate and R1's explicit different-owner refusal. This is not the rejected extra-activation mapping and does not change button hosting.

## T1: implicit tonal AppBar fitting

### Confirmed cause and inspected native comparison

Implicit profile3 (`IconButton.filledTonal`) is excluded from `ButtonConfiguration.usesToolbarContentOnlyIcon`. It selects a standalone glass factory even in an AppBar. The existing outer-background correction correctly suppresses the redundant toolbar surface and isolates that factory, but cannot change its standalone fitting. Both ordinary and menu controls therefore share the defect. Menu association is not its cause.

The earlier filled-toolbar-default correction explicitly retained tonal configuration. This proposal changes that contextual default; it does not promote an ordinary UIButton into a system UIBarButtonItem and is not F2.

[Inspected native comparison](evidence/native-tonal-comparison.png): rows are current standalone mapping dark, proposed contextual mapping dark, current standalone mapping light, proposed contextual mapping light. All three columns use the same regular-weight SF ellipsis, UIView/toolbar context and theme; columns are leading menu, action menu, ordinary action. This is an independent UIKit probe, **not implemented Natively support**. The candidate retains UIButton custom views for all three. Native painted surfaces measure132×132 pixels on the3× simulator (44×44 points); no dimensions are imposed on the native controls. The foreground retains its symbol configuration and alignment. Native opening and selection succeeded in both themes. XCTest result `independent-tonal-matched-26.xcresult` contains8 original frames and one executed test; the earlier zero-test and wrong-fixture runs are not acceptance evidence.

### Exact amendment and minimum implementation

On iOS26+, eligible implicit tonal AppBar icon controls use the existing content-only toolbar fitting policy and an isolated ordinary toolbar background. Retain the same configured-button/custom-view identity before and after menu association. UIKit owns the isolated glass surface, its size, motion and feedback; Natively supplies no geometry or painted background. Tonal remains non-prominent and retains native adaptive foreground/background contrast.

- Extend the existing `usesToolbarContentOnlyIcon` profile eligibility to profile3; retain every existing explicit-factory, geometry, palette, control-size and corner exclusion.
- In the existing item configuration/background owner, when no explicit sharing property is supplied, isolate only an eligible implicit tonal control (`profile == 3`, omitted appearance, content-only policy true). Explicit sharing/prominence and explicit AppBar action grouping continue to win; a developer-requested multi-item group may legitimately own a capsule. Reuse existing singleton grouping. Existing configured glass factories still suppress their redundant outer background.
- Explicit appearances/geometry retain their native factories. Clearing restores the contextual default. Body buttons (`hosted == false`), pre-iOS26 behavior, other constructor defaults, glyph contrast, live subtree allocation, Android output and ordinary-button representation selection are unchanged.
- No Dart button constructor, public API, ABI, measurement message, dependency or new styling mechanism. Both native measurement and construction already consume the same configuration policy.

Exact files: `NativelyMeasurementHost.swift` (existing policy), `NativelyIosHost.swift` (existing background-sharing default), focused `ConfiguredButtonFittingTests`, `NativelyIosTests`/`AppBarSubtreeTests` and existing task-owned real-input fixture; current native mapping docs/ADR-0047 cross-reference this bounded contextual default.

Regression requirements: failing-before implicit tonal content policy and native background ownership; ordinary/menu pairs in both AppBar slots; retained UIButton identity across association/style changes and clearing; explicit factory exclusions; body and older-runtime unchanged; actual foreground/background/touch measurements and idle/pressed/open/dismissed visual checks on26.4/27.0, light/dark, RTL/larger text, and live avatar State/clipping/badge retention. Assertions alone do not establish visual acceptance. Existing fitting/background and R1 evidence remains valid for its original scope.

Existing abstractions inspected: shared `_ButtonConfiguration.resolve`, `_ordinaryRequiresHostedControl`, native `ButtonConfiguration.usesToolbarContentOnlyIcon/effectiveIOSAppearance`, `configureNativeButton`, hosted measurement, item background owner and singleton grouping, subtree slot allocation. Reason a new abstraction is necessary: none.

Ownership analysis: Dart owns constructor intent and explicit styling; Natively resolves contextual policy and retains association/control identity; UIKit owns background fitting, foreground layout, native feedback and presentation. Existing ownership is sufficient; the wrong contextual default is the defect. Approval is required because the accepted earlier correction explicitly preserved tonal standalone configuration. This proposal does not claim all variants should look identical and does not override explicit styling.

## Contract references

Existing accepted R1 evidence and Apple's public UIControl context-menu hooks are reused: [willEndFor](https://developer.apple.com/documentation/uikit/uicontrol/contextmenuinteraction(_:willendfor:animator:)), [animator completion](https://developer.apple.com/documentation/uikit/uicontextmenuinteractionanimating/addcompletion(_:)), [performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()). Documentation supplies the lifecycle boundary; actual independent execution establishes conditional cross-button acceptance, not a guaranteed timing SLA.

Flutter API verified: existing complete MenuAnchor/MenuController/button audit reused; no additional API admission.
Flutter baseline:3.47.2/Dart3.13.2, framework d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: asynchronous native activity observation and conditional native request admission remain explicit.

## Implementation outcome

R2 and T1 are implemented and validated within their bounded scope. See the [current report, matched visuals, failures and remaining acceptance](README.md). This does not close Phase15.

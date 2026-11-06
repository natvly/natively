# F2: one configured iOS AppBar IconButton baseline — proposal only

**Not implemented or approved. F1 is rejected and closed.** This is a different
trade-off: preserve direct application-menu opening and association-independent
appearance by changing the ordinary simple-icon baseline, rather than introducing
an intermediate menu. No new Dart menu/button API is proposed.

## Exact conflict and recommendation

The October26 correction deliberately retained simple ordinary icons as system
UIBarButtonItems. MenuAnchor currently forces the existing configured UIButton
host, even for identical content. That buys callback-authorized direct opening
with public UIControl.performPrimaryAction on17.4+, but changes native fitting.
A UIBarButtonItem is not a UIControl and has no corresponding public imperative
menu opener. Native automatic item.menu activation cannot implement an ordinary
callback that may choose whether to call MenuController.open(). Private backing
view lookup, synthetic input and an intermediate edit menu are not solutions.

Matched independent UIKit probes reproduce the current difference with the same
native-sized ellipsis, toolbar, window and theme. On27, the system icon is36×36pt;
the default configured glass icon is44×34⅔pt. On26.4 the latter is36×34⅔pt.
All centers are y84pt. Public mini/small presets in the earlier fixed-symbol probe
do not reproduce the system item. Equalizing frames would not equalize painted
surfaces or native feedback, and would replace platform fitting with arbitrary
geometry. The [visual comparison](evidence/matched-ios.png) labels current
production and the independent **F2 probe** separately.

Recommend a single existing configured UIButton representation for all AppBar
IconButtons from initial mount, independent of MenuAnchor. The independent F2
phase1 probe shows identical configured ordinary/menu icons with a direct flat
application menu, including icon/avatar opening and dismissal in both themes on
both approved simulators. This is evidence of native feasibility, not implemented
Natively support or production acceptance.

## Proposed bounded ADR-0047 / ADR-0037–0038 amendment

> For iOS AppBar IconButton content, representation selection shall not depend on
> MenuAnchor association. Use the existing configured UIButton host from initial
> mount for both ordinary and menu-bearing icons. Reuse its native fitting,
> configured appearances, subtree allocation, event authority and item retention.
> Ordinary callback activation remains ordinary. A current enabled callback may
> request direct application-menu presentation through the existing UIButton
> presenter on iOS17.4+. No intermediate menu is introduced by this change.
>
> This supersedes the October26 system-item preference for simple ordinary icons,
> including contextual filled icons. Their idle surfaces and fitting consequently
> change to the native configured-button baseline. Explicit configurations remain
> native. Background-owning glass factories continue using hidesSharedBackground
> plus singleton isolation; plain content and semantic prominence remain bar-owned.
> No public constructors, parameters, capabilities, ABI, menu hierarchy or callbacks
> are added. Do not incidentally admit previously rejected visual combinations.
>
> TextButton/Button, navigation/back, search, automatic More/overflow and arbitrary
> AppBar subtrees retain their existing mappings. Android retains its normal View
> representation and Compose menu presenter.

## Runtime boundary, without hiding the unresolved case

F2 answers the demonstrated modern-iOS fitting/direct-opening conflict. It does
**not** supply a new public imperative flat-menu API for iOS16–17.3. The previously
approved edit-wrapper implementation on that range requires an extra activation
and remains unaccepted on an actual older runtime. If the latest direct-opening
requirement applies to that range too, this existing fallback does not satisfy it.
Do not silently ship that departure, raise the runtime floor, drop checked/actions,
or reinterpret F1 as approved. A separate older-runtime contract decision is needed;
no supported flat alternative was established in the completed controller probes.
The More/overflow mapping is distinct from this visible-trigger proposal.

## Minimum implementation inventory, if approved

- `text_button.dart`: make existing iOS AppBar IconButton configured-host selection
  independent of menu association and reuse pre-resolved bar style. Preserve all
  existing constructor semantics, explicit-style validation and theme handling.
- Existing configured measurement/hosting owners: reuse unchanged sizing and actual
  image/subtree allocation. Preserve the follow-up prominence contrast correction.
- `NativelyIosHost.swift`: retain item/UIButton/slot; current MenuAnchor owns UIMenu
  association only. Existing background9...12 policy and group partition stay.
- Existing widget/native tests: equivalence with and without association for default,
  filled, explicit plain/glass; add/update/clear; enabled/null-disabled; native identity,
  explicit colors/state/clearing, RTL/theme and neighboring groups.
- Actual generated-host icon/avatar input: one callback-authorized direct opening,
  selection once/current callback, outside dismissal, repeated opening, removal;
  compare painted bounds and press/post-dismiss frames against the retained probe.
- Update ADRs, API/platform behavior notes and supported-surface limitations only
  after tests pass. No renderer, coordinator, replay, forced dimensions, dependency
  or new native view type.

Ownership remains Dart intent/content; Natively configuration/association/validation;
UIKit presentation, drawing, fitting, focus, motion and accessibility. A common
initial representation removes the menu-created representation change; no new
synchronization mechanism is needed.

## Exact decision requiring approval

Approve or decline **changing the ordinary iOS AppBar IconButton baseline to the
same configured UIButton path**, with the visible differences demonstrated by the
independent F2 probe. This changes the accepted native mapping, so AGENTS.md's
architecture approval rule applies. It is not a request to reconsider F1. The
older-runtime direct-opening conflict remains explicitly separate and unresolved.

Primary API references reused from the completed assessment:
[performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()),
[UIButton.menu](https://developer.apple.com/documentation/uikit/uibutton/menu),
[showsMenuAsPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/showsmenuasprimaryaction),
[hidesSharedBackground](https://developer.apple.com/documentation/uikit/uibarbuttonitem/hidessharedbackground).
Design guidance is not evidence of an imperative opener or identical native factories.

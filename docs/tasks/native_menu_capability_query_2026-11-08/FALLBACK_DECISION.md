# Native flat-action fallback — approved implementation

8 November 2026. The owner approved the bounded iOS16–17.3 action-sheet mapping.
ADR-0047 was amended before production implementation. Implementation and focused
checks are complete; **actual older-runtime execution remains unavailable** and
is required before claiming that platform range validated. N1 is untouched.

## Contract and existing owners

Existing abstractions inspected:
- MenuAnchor/MenuController admission, descriptors and ordinary callback authority.
- Retained button association, NativelyMenuPresentation, native current-action
  selection validation, lifecycle/route retirement and presentation observations.
- Existing public primary-action/UIMenu and earlier availability probes. Automatic
  UIButton menus would bypass callback-controlled opening and remain unsuitable.
- Public UIKit UIAlertController.actionSheet/UIAlertAction and popover source APIs.

Reason a new abstraction is necessary: none. The existing menu owner now admits
an additional native representation. There is no new public constructor,
transport, mutation opcode, navigation route or synthetic button activation.

On iOS16–17.3 the existing menu capability export reports **6**, a distinct branch
rather than a superset of5. Android and iOS17.4+ retain5. The existing base query
admits6 only on its matched older UIKit runtime; an OS number alone cannot upgrade
an older host. Unknown protocol/runtime combinations still reject.

The fallback accepts flat unstyled MenuItemButton text actions. Existing
descriptors3/5 carry text, disabled/null callbacks and destructive roles to native
UIAlertActions. UIKit supplies Cancel or native outside-popover cancellation.
CheckboxMenuButton, icons, submenus, nonnull styles and preferred element sizes
reject before publication; no checked state, hierarchy or styling is discarded.
Body/AppBar trigger composition admission remains independent.

A normal retained IconButton callback may call controller.open(), close(), or
choose not to open. Only an explicit accepted request presents the native action
sheet. The actual visible button and current bounds supply popover sourceView /
sourceRect; there is no detached surrogate or guessed screen coordinate.

`isOpen`/onOpen observe completed native presentation, not the request. Existing
configuration/token/current-row checks select current callbacks once and refuse
stale/removed/disabled actions. Cancel, adaptive dismissal, programmatic close,
removed/disabled trigger and route retirement use the existing presentation owner.
Completion/delegate callbacks finish lifecycle observation. No timer, queue,
retry, polling, event replay or custom presentation animation is introduced.

Ownership analysis:
- Dart owns immutable commands, current callbacks and explicit open/close intent.
- Natively owns admission, retained trigger association and matching native
  presentation observations/current-action validation.
- UIKit owns button feedback, sheet/popover appearance, edge avoidance,
  accessibility, selection, cancellation and dismissal.

Platform requirement being satisfied: native command presentation without
replacing ordinary callback-controlled activation. Existing ownership suffices;
only the approved platform representation was missing.

## Chat integration

ChatOptions now always uses its existing flat MenuAnchor on matched hosts. Its
single-phone configuration and commented alternatives remain preserved. The
full-page FallbackActions substitute is removed. No application imports framework
internals or checks platform/version numbers. A genuinely incompatible host must
be handled explicitly by an application using MenuAnchor.isSupported(context);
Chat does not silently substitute a routed page. Current newer-iOS/Android menu
behavior and callbacks are unchanged.

## Fresh evidence and limits

- Twelve iOS tests pass: MenuAvailabilityTests and NativeMenuTests, including the
  selected runtime/capability branch, flat descriptor admission/rejection,
  disabled/destructive/Cancel native actions and existing current-row authority.
- 158 combined Dart tests pass across menu, Chat identity and text regressions.
  The new matrix includes iOS16/16.7/17/17.3 with6, rejection of checks/submenus/
  icons/styles, and rejection of6 on incompatible platforms/runtimes. Controller
  and ordinary callback authority remain covered. These are host-snapshot tests,
  not actual older-device execution.
- A disposable independent public UIKit probe runs on the approved iOS27
  simulator. Its actual presentation completion sees presenter/window attached;
  action selection occurs after dismissal; adaptive outside cancellation observes
  removal. The actual probe screen was inspected. This establishes public callback
  ordering there, not iOS16–17.3 appearance or runtime acceptance.
- Both Chat application builds pass. Newer iOS/Android actual menu behavior is
  reused from unchanged-path acceptance; the action sheet itself has not executed
  on an older runtime. Native source compiles against the supported deployment
  floor, which also does not replace actual older-runtime execution.

[Framework source/log/probe provenance](evidence/fallback/PROVENANCE.json) records
hashes and reproduction commands. Earlier failed native menu options and original
capability-query evidence remain historical, with their checksums unchanged.

Required prerequisite: an existing approved/free iOS16–17.3 target, or separate
approval for access to an appropriate target. Installed26.4/27.0/27.1 runtimes
cannot validate this fallback. No new runtime, simulator or phone operation was
performed. Narrow/RTL/large-text/light/dark action-sheet appearance and actual
older-host route-retirement/cancellation still need that execution. The extension
is implemented, not declared fully accepted.

Flutter API verified: reuse the complete pinned MenuAnchor/MenuController audit;
no new Flutter-shaped constructor. Baseline: Flutter3.47.2 / Dart3.13.2,
d3b14c876900e553bc736ca19295fc09e3853e8e. Intentional deviation: native action-sheet
presentation on the stated range, not Flutter overlay/UIMenu appearance parity.

Primary API references: [actionSheet](https://developer.apple.com/documentation/uikit/uialertcontroller/style/actionsheet),
[performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()),
[popover sourceView](https://developer.apple.com/documentation/uikit/uipopoverpresentationcontroller/sourceview).
The installed public SDK and retained earlier probes establish availability;
modern probe results do not imply older-runtime acceptance.

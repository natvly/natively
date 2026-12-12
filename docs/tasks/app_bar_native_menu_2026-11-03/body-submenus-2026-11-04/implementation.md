# E1–E4 implementation and acceptance — 4 November 2026

**Experimental implementation; acceptance incomplete and not commit-ready. Phase 15 remains open.**
The owner approved the bounded [E1–E4 amendment](proposed-amendment.md) in attachment
91067ad3-054e-4317-af64-f83fa1dbac28. ADR-0047 and ADR-0045 record that provenance.
This report concerns the body/hierarchy extension, not all concurrent checkout changes.

## Implemented contract

MenuAnchor associates one actual mounted eligible button in the body or AppBar.
Ordinary null callbacks disable the control; an enabled callback may decline or
call MenuController.open(). No nativeMenu property exists on ordinary buttons.
The existing native presentation owner handles the request; there is no hidden
anchor, synthetic user gesture, custom menu renderer, retry timer or replay queue.

SubmenuButton is a restricted declaration with key, leadingIcon, menuChildren and
required nullable child (the admitted value is a nonempty plain Text). Empty
children disable the branch; nonempty all-disabled descendants keep it accessible.
MenuItemButton/CheckboxMenuButton retain the existing plain label/resource-icon,
checked/disabled and explicit icon-tint mappings. Omission/clearing restores native
defaults. No public menu row style or arbitrary row composition is added.

Current callbacks, leaf membership and every current ancestor authorize selection.
A stale visual action cannot invoke a removed, disabled or replaced branch/leaf.
Native open menus may retain snapshots; updates are not replayed over native
interaction. Reopening uses current data. Root onOpen/onClose/isOpen report native
root presentation, not child navigation. close() dismisses the hierarchy;
closeChildren() retains its attached-flat no-op and throws UnsupportedError for
hierarchical anchors. Child controllers/observations are not admitted.

Live body IconButton content reuses passive subtree hosting. A finite max-width
and max-height are required; use existing ConstrainedBox/SizedBox when a parent
offers an unbounded axis. The example demonstrates this explicitly. Dart retains
outer layout ownership. Preferred content is measured loosely, supplied to the
existing native whole-control fitter, then laid out in its actual tight native
content allocation. Preferred extent and allocation remain distinct.

Android retains official Material3 **1.5.0-beta02** Expressive popup/group/item/check
components. Child popups use public End providers and focusable PopupProperties.
Native windows own focus, Back, placement, insets, clipping and motion. Enter opens
a submenu in the independent probe; exact Flutter left/right-arrow and hover-delay
behavior is not promised. Android automatic overflow remains AppCompat and can
look different. UIKit uses nested UIMenu/UIAction and the retained UIButton's
public >=17.4 primary-action path. AppBar fitting/background grouping remain
toolbar policy, rather than standalone-body styling.

## Existing owners and exact changes

Existing abstractions inspected:
- MenuAnchor scope/row Elements, MenuController, membership tokens and event authority.
- Configured button Elements, HostedContentElement/HostedRootElement and native slots.
- ConfiguredButtonMeasurementRequest, cache, shared FFI/dev measurement transport.
- Android NativelyAppBarMenu and UIKit NativelyMenuPresentation/current registry.
- Native publication/route checks, viewport layout callbacks, teardown and host reset.

Reason a new abstraction is necessary:
- Only SubmenuButton adds a public declaration; it adds no layout node/native row View.
- Paired preferred content dimensions extend the existing configured fitting request;
  rectangular live content cannot be represented faithfully by a square resource icon.
- Existing presenters, subtree slots, native factories and lifecycle owners are extended.
  No renderer, navigation coordinator, measurement service or synchronization owner is added.

Ownership analysis:
- Dart owns: current declarations/callbacks/check values, keys, live content State,
  structural layout constraints and body outer frames.
- Natively owns: association, recursive pre-effect validation, current action authority,
  existing transport/cache and native allocation translation.
- Native platform owns: actual control input/feedback, menu hierarchy, positioning,
  animation, focus, accessibility interaction and dismissal.

Platform requirement being satisfied: real body controls have no toolbar container;
hierarchical native menus require recursive declarations and transient native child
popup state. Why existing ownership is insufficient: the previous assumptions were
flat and AppBar-only. Fake toolbar anchors or Dart-owned presentation would violate E1–E4.

The body association inspection exposed an iOS slot bug: a body button could be
removed from its original parent and passed to an AppBar-mode slot. The existing
association loop now passes body mode and preserves its original parent; the slot
is a passive descendant of that button. Its accessibility list does not enumerate
its ancestor. Tests assert parent/control identity, unchanged outer frame, update
and removal. Android's submenu arrow initially used an unrelated legacy font
codepoint; it now uses the pinned Icons.chevron_right glyph, mirrored for RTL.
The corrected Android glyph is build-tested; fresh runtime inspection is blocked
by the emulator crash described below.

## Protocol, dependencies and inventory

ABI **8**, existing symbols, mutation/event kinds and payload lengths are unchanged.
appBarMenuVersion **3** admits strict recursive JSON3/body association while preserving
flat AppBar JSON2. Global tokens are unique across the complete tree. Body/hierarchy
requests never silently flatten or downgrade. appBarSubtreeVersion **2** includes
existing AppBar1 plus body hosting. NATM/NATR **23** adds paired preferred dimensions
to the existing configured fit: 16-byte envelope, 192-byte fixed request plus strings,
same 52-byte result. Canonical absent resource fields, concrete typography, serial,
finite dimensions and native representability are validated. Mixed request versions
are split through the existing transport and returned in original order.

No dependency, compiler, deployment-floor, signing or generated build-template change
is added by E1–E4. Existing compile37/Compose configuration from the approved menu
integration is reused. Normal generated Android and iOS builds include these sources.
See [change inventory](implementation-evidence/inventory.md) and the normative
[wire table](../../../FFI_ABI.md#body-menuanchor--recursive-hierarchy--adr-0047-e1e4).

## Fresh verification and remaining gates

See [evidence ledger and reproduction](implementation-evidence/README.md). Focused
results: **20 widget tests, 27 FFI tests, 6 measurement-cache tests, 5 Android native
tests and 31 UIKit native tests pass**; scoped analysis is clean. Native tests
include independent UIKit fitting comparisons, not expectations computed by the
same fitter under test. Earlier MaterialButton comparison evidence retains its
original scope; the fresh Android5-test run covers recursive models/validation.
Normal generated APK and simulator builds pass.

Application-run results and the final acceptance matrix are recorded in the ledger.
Failed test/fixture/environment logs are retained separately from passing evidence.
Property/unit assertions alone do not establish visual or accessibility acceptance.

Fresh actual input on iOS26.4 and27.0 passes body icon/text/live-avatar and AppBar
icon/avatar direct opening, two submenu levels, checked/disabled selection,
callback replacement, local theme/RTL/text-scale updates and outside dismissal.
An additional iOS27 body-only screen passes without an AppBar: scroll completely
conceals the anchor, programmatic open refuses, scrolling back and reopening works.
Another actual test verifies three settled opening/dismissal cycles, root-versus-child
observation and an emptied disabled branch with a reachable enabled sibling action.
Native screenshots and an18-second opening/navigation/dismissal excerpt are retained.
These are application results, separate from the reused official-component probes.
XCTest sufficient-description/trait audits pass on body controls and the deep native
menu. VoiceOver traversal is still unverified. A fresh Escape-key dismissal test
fails; identical input also leaves both controlled and automatic independent UIKit
button menus open. That comparison establishes no Natively-specific defect or
keyboard-dismissal acceptance; the failed assertions and reference are retained.

**Another integration blocker is confirmed:** removing three sibling button owners
in one build throws `Publication boundary already has an admission` in the shared
publication/reconciliation path, even without opening a menu. The original valid
fixture and failed input are retained. A dedicated single removable Column subtree
passes teardown on both simulators, but does not resolve the sibling case. The
concurrently edited publication mechanism was left untouched; this conflict must
be resolved before owner-removal acceptance can be complete.

The emulator-5554 qemu host crashed with SIGSEGV at 18:43:06; adb subsequently listed
no emulator. It was not restarted and the unrelated automation session/settings
were not touched. Android production root opening and idle content were inspected
before that failure; deep selection/Back/keyboard/TalkBack acceptance remains open.

**iOS 16–17.3 remains a hard prerequisite.** No existing authorized runtime in that
range is installed. The retained edit-menu wrapper has a documented unresolved
direct-opening conflict. Modern simulators, compile checks and the iOS18 XS do not
verify that behavior. No extra activation, essential-action no-op or raised floor
is substituted. Actual input on an authorized older target and resolution of that
conflict remain required before cross-floor acceptance.

Fresh release-size/startup/memory measurements of this extension are not available.
The earlier **831,146-byte** result is an independent probe; **770,420 bytes** is the
previous flat-menu integration delta, linked from the assessment README. Neither
measures E1–E4. No estimates are presented as measurements.

Flutter API verified: MenuAnchor, MenuController, MenuItemButton, CheckboxMenuButton,
SubmenuButton; the complete [audit](api-audit.md) reuses the previous full inventories
and classifies all 21 SubmenuButton and 26 styleFrom parameters.
Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: restricted declarations/content; native surfaces/motion,
placement and keyboard behavior; asynchronous root observation; no hierarchical
closeChildren, child controller/observer or complete Flutter style/focus facade.
The two pinned Flutter oracle tests establish intended Flutter semantics and are
not represented as end-to-end Natively conformance acceptance.

Runnable source: [body and AppBar icon/text/live-avatar menus](examples/body-and-appbar-menus.dart.txt).
Counter Dart, sample application, Xcode project and unrelated concurrent changes
were not edited by this extension. No staging, commits, pushes, Python, new devices,
physical-device operations or cross-chat communication occurred.

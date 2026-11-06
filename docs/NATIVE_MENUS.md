# Native MenuAnchor menus (experimental)

MenuAnchor/MenuController and admitted MenuItemButton, CheckboxMenuButton and
SubmenuButton declarations are available on Android API24+ and **iOS17.4+**.
Natively's framework minimum remains iOS16. On iOS16–17.3 the host reports menu
capability0: there is no admitted visible-trigger fallback or silent no-op.
Choose a meaningful application alternative before constructing an anchor.

Use the existing public `NativeControlRootElement.measurementContext` snapshot
from `package:natively_widgets/natively_widgets.dart`. Bootstrap seeds it before
application build. `appBarMenuVersion` known2/3 permits flat AppBar menus; body
anchors/submenus require3. AppBar button hosting1 remains required; composed body
content additionally requires subtree2 and NATM/NATR23. Unknown versions are not
forward-compatible guesses. The snapshot's platform is1 for UIKit and2 for Android.
This lower-level snapshot is not exported by the canonical `natively` facade.

The [complete executable application example](tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/examples/availability_fallback.dart)
checks the actual snapshot and runtime before building MenuAnchor. It presents
Show Completed as a checked menu action with disabled Export on admitted hosts;
on unavailable hosts the ordinary icon directly toggles the same setting. It
keeps application functionality rather than discarding essential actions. A
standalone application's pubspec must declare `natively` and `natively_widgets`.
No invented `PlatformCapabilities.of` or menu-specific capability service is used.

A declaration outside this advertised contract fails existing unsupported-request
validation (`UnsupportedError` before controller attachment/publication). Native
prevalidation rejects unavailable menu descriptors/commands before effects. This
is the existing policy for requests outside an admitted feature contract, not an
availability-only exception for an otherwise admitted runtime. An unattached
controller keeps existing semantics: `isOpen == false`, `open()` and
`closeChildren()` throw StateError; `close()` is harmless. Do not construct an
unavailable anchor and expect an inert menu or an ordinary-button fallback.

Ordinary buttons have **no nativeMenu argument or internal button configuration**.
Null onPressed disables the whole trigger. Enabled onPressed is an ordinary
callback: it may call controller.open(), close(), or decline opening. MenuAnchor
owns association with the same retained native button; there is no input overlay.
An item callback being null disables that row independently. Checked values remain
application state; selection calls the current callback once. Removed/disabled
rows and disabled/removed owners cannot invoke stale actions, even when native
visuals retain an earlier snapshot. Reopening uses current declarations.

Android uses official Compose Material3 1.5.0-beta02 Expressive popups from the
existing View anchor. Automatic AppBar overflow stays AppCompat and can differ
visually. UIKit17.4+ opens UIMenu directly on the actual UIButton through public
primary-action APIs, only when the ordinary callback requests it. UIKit automatic
More is a separate source: an application menu requested there retains its approved
edit-menu wrapper and an extra activation. Ordinary automatic overflow itself
remains unchanged on older framework runtimes; it does not admit MenuAnchor there.
Native components own drawing, placement/edge avoidance, motion, focus, interaction
and accessibility. Native snapshots may retain old labels/check decoration until
reopening. No continuous Dart replay is used.

Omitted explicit styling retains native defaults; clearing restores them. Existing
button appearances, contextual AppBar fitting, tonal/background ownership, glyph
contrast and passive live-avatar content are unchanged by association. Supported
row styles follow the [complete API classification](tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/menu-anchor-surface.md)
under the accepted ADR; arbitrary Widget rows, Flutter overlays,
custom placement/focus policy and unsupported styles are not implied. Hierarchical
menus use native submenus; closeChildren is an attached flat no-op and throws
UnsupportedError for hierarchy. close() dismisses the complete native menu.

Controller observations are native and asynchronous. A request is not an opening.
R1/R2 allow fresh explicit requests while older native dismissals finish; matching
configuration identity protects each current controller. No retries or delays.
Android matched native keyboard evidence verifies Down/Tab focus, activation,
Back child return and Escape root dismissal; Left/Right did not navigate children
in either reference or Natively. UIKit hardware-keyboard input remains unverified;
XCTest key calls did not establish delivery. Manual VoiceOver is explicitly
deferred. These are experimental acceptance limitations, not passing checks.

Flutter API verified: the bounded MenuAnchor/MenuController and row surface,
including SubmenuButton, uses the retained complete audit. Flutter baseline:
3.47.2 / Dart3.13.2, framework d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations include native popup layout/appearance, asynchronous root
observations, admitted runtime boundaries, restricted declarations and child-only
control. The audit classifies omitted parameters; no full Flutter parity is claimed.

[Current availability evidence and older-iOS follow-up](tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/README.md).
Phase15 remains open. F1 is rejected, F2 unapproved and N1 pending/unimplemented.

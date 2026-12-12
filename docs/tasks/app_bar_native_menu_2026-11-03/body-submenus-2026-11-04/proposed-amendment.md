# ADR-0047 / ADR-0045 extension E1–E4 — owner approved

2026-11-04. **E1–E4 explicitly approved by the owner in this chat; implementation
is experimental and acceptance remains incomplete.** Approval provenance is the
attachment beginning ‘Approve E1–E4 in’ (91067ad3-054e-4317-af64-f83fa1dbac28).
This approves the exact bounded decisions below, not completion or cross-runtime
admission. Existing D1–D4/R1 remain accepted; F1 remains rejected and closed.

## E1 — body anchors through the existing button and presentation owners

Extend MenuAnchor's eligible placement from AppBar-only to an ordinary mounted
IconButton or TextButton/TextButton.icon outside AppBar, including a passive live
IconButton content subtree under E2. Button keeps its existing constrained-content
contract; this extension does not add arbitrary Button children or button APIs.
Exactly one terminal native button remains required. Existing StatelessWidget,
StatefulWidget and layout wrappers may surround it; multiple buttons, interactive
descendants inside an avatar, arbitrary rectangles and hidden surrogate anchors
are not admitted.

Ordinary `onPressed: null` remains disabled. Association never changes ordinary
button configuration, appearance, layout or identity. The current enabled callback
may decline or explicitly call `controller.open()`. Programmatic open does not
invoke that callback. A disabled, detached, clipped-out, unpublished or inactive
route anchor refuses opening. A partially visible scrolled control uses its real
native bounds and native edge avoidance; becoming fully concealed dismisses the
presentation. This requires acceptance tests, not an inference from a View frame.

Use the current registered native control identity for body association; retain
the existing native bar item identity for AppBar/overflow source selection. Do not
manufacture a UIBarButtonItem, fake bar, View, gesture layer or navigation owner
for a body button. Generalize existing availability/publication/route checks to
both registry representations. Keep the current one-active-application-menu rule.

Android reuses the existing lazy passive ComposeView/presenter under the existing
native root/lifecycle owner. Actual mounted View bounds feed the public native
position provider. The existing pre-draw/attachment path handles movement and
visibility; remove its listener and dispose its composition on host reset or
owner teardown. Reuse that owner for a body-only screen, with no AppBar required.

UIKit >=17.4 reuses the retained configured UIButton, internal UIMenu association,
public `performPrimaryAction()` and existing authorized-primary-action hooks.
MenuAnchor integration owns that internal association. It is never an ordinary
button property. Existing R1 dismissal/configuration identity rules apply to body
buttons without a second presentation lifecycle. UIKit owns positioning and motion.
AppBar contextual content-only fitting and shared-background grouping remain
AppBar-context policy; do not apply them to standalone body buttons.

Keep controller attachment/replacement, asynchronous native isOpen/onOpen/onClose,
current callbacks, teardown reset and refused-request behavior. No remembered
opening intent, timer, retry or desired-state replay. Owner removal, disabling,
clearing all root declarations, route retirement and host reset use existing
dismissal owners. Compatible updates retain the native control and content State.

## E2 — body live content through existing subtree hosting and native fitting

Amend ADR-0045's AppBar-only scope to admit the same passive content in body
IconButton.icon/selectedIcon. Reuse _HostedContentElement/_HostedRootElement,
presentation-root registration, LayoutNodes, native slots, bounds events and
current image loaders. No public Avatar, body host widget or snapshot avatar.
The native button remains the sole input/accessibility action; decorative avatar
content remains application-owned. Native pressed feedback need not fade/tint
independently hosted descendants, as already accepted in ADR-0045.

Unlike a frameless AppBar item, the **body outer button remains Dart-parent laid
out**. Within finite parent max-width/max-height, the existing layout owner first
measures its one mounted content subtree under loose finite constraints. Supply
that preferred extent to the existing native configured-button fitter. The fitter
uses the same detached control/configuration, native insets/minima and application
bounds as the mounted control. Dart constrains the returned whole-control extent;
the native slot reports its actual image/content rectangle and the same subtree
receives final tight local constraints. The existing canonical body frame remains
authoritative: a preferred-size change must not independently resize its native
outer frame. Preserve preferred extent separately from clamped allocation.

Finite constraints are required for this new composed body path. In an unbounded
axis the application must supply a finite constraint with existing layout widgets;
fail clearly rather than substitute screen size, zero or a magic button size.
Ordinary projected icon/text button intrinsic fitting is unchanged. This does not
introduce a general arbitrary-content button layout system.

**Exact capability and measurement change:** extend existing appBarSubtreeVersion
from 1 to 2; 2 includes 1 plus composed body IconButton hosting/fitting. Existing
AppBar clients accept known versions 1/2; body composition requires 2. No C symbol
is added. Extend existing configured-button request/key with an optional paired
preferred content width/height. Both values participate in metric identity.

Reserve **NATM/NATR version 23** for these requests (not used in the inspected
checkout). Keep the existing 16-byte envelope and configured-button kind 1.
Each request has the existing common configured-button record (136 fixed bytes
plus its existing length-prefixed strings), the existing 40-byte empty title/icon
content extension, then preferred width f64 LE and preferred height f64 LE.
Thus record length is 192 plus string bytes. family=2, title empty, titleMode=0,
iconTag=0, no selector/runs/icon gap/placement/mirroring; content extension bytes
are zero. Concrete typography validation follows the existing concrete request
rules, **not** the current `wireVersion >=13` Android-optional-typography shortcut.
Native font parameters are not a second way to measure the composed Text subtree.
Preferred dimensions must be paired, finite and nonnegative; native unit
conversion must remain representable. Current style/control-size/corner/padding
and parent bounds keep their current validation and meaning. Reject extra bytes,
noncanonical absent icon fields, stale context or unsupported capability before
native effects. No v14 icon-scale suffix is needed for absent resource icons.

NATR23 reuses the existing 52-byte configured-fit result record (kind 1, width,
height, zero baseline/reserved fields and matching context serial). Existing
measurement versions, normal configured buttons and AppBar fitting stay intact.
Use the existing measurement C entry points, cache, transport and native factory;
do not add another measurement service. The existing 48-byte hosted-bounds event,
role-2 association and preferred-size properties are reused unchanged.

## E3 — bounded SubmenuButton declarations and native hierarchy

Admit this pinned-baseline subset as a restricted declaration Widget, not a
Flutter-painted StatefulWidget row:

```dart
const SubmenuButton({
  Key? key,
  Widget? leadingIcon,
  required List<Widget> menuChildren,
  required Widget? child,
});
```

No invented `enabled`, `onPressed` or selection callback: the pinned Flutter
SubmenuButton has none. Empty menuChildren disables the submenu. Nonempty children
enable it even if every leaf is disabled. To disable a branch while preserving
its declarations in application State, pass an empty menuChildren list; removed
members lose their membership tokens normally. Disabling the whole trigger is
independent. Arbitrary nonempty disabled submenus need a separate public contract
and are not silently approximated with a new parameter.

MenuAnchor and each SubmenuButton accept recursive lists of the three admitted
declarations only. Labels remain nonempty plain Text. leadingIcon has the same
supported resource/direction/tint projection as MenuItemButton, including native
default restoration when cleared. No arbitrary child controls, menu styling,
custom trailing widgets or public preferredElementSize. All untouched baseline
members retain their previous classifications; see api-audit.md.

UIKit maps nonempty branches to public nested UIMenu children, leaves to existing
UIActions and check state. An empty branch becomes a disabled UIAction with its
label/icon: public UIMenu has no UIAction-style disabled attribute and there are
no children/actions to discard. UIKit owns its submenu affordance and navigation.

Android retains approved Material3 1.5.0-beta02 Expressive DropdownMenuPopup,
DropdownMenuGroup, DropdownMenuItem and CheckableDropdownMenuItem. Use the official
cascading-menu composition with native End position providers for child popups,
and **public PopupProperties(focusable=true) for child popups**. The official
sample uses false; the isolated API36 probe demonstrates that true allows native
D-pad/Enter traversal, child Back dismissal, parent re-entry and leaf selection.
Native components own focus, Back, outside dismissal, clipping and animation.
No new dependency, custom drawing, key handler, arrow navigation emulator or
second coordinator. Expansion state hoisted within the existing native presenter
is transient component state, not Dart-controlled navigation state.

Do not promise Flutter's Right-arrow/Left-arrow or hover-delay behavior. In the
tested native pattern Enter activates a submenu; Right alone did not. Outside
input on the tested popup stack dismisses the top child, leaving its parent; a
further outside input dismisses the root. Preserve and test platform behavior.
Native TalkBack traversal/announcements and deeper/narrow/RTL popup behavior are
acceptance gates, not established by this keyboard probe. If they fail essential
access, stop with the exact native constraint; no silent AppCompat substitution.

Extend existing _MenuRowElement child reconciliation, continuous membership
tokens and leaf lookup recursively. Native and Dart must validate the current
owner/trigger plus **every current ancestor** and the selected leaf. Removed,
emptied, disabled or replaced ancestors invalidate stale visual leaves. Structural
submenu tokens never dispatch application selection. Checked selection resolves
the latest declaration value and callback, then dismisses natively once.

Open native menus may retain their immutable hierarchical snapshot; changes do
not replay state into an active native interaction. Native hierarchy traversal
does not fire root onOpen/onClose. Reopening uses current labels/icons/checks and
children. Updating/removing native association preserves compatible controls and
the prior AppBar fitting/background policy.

## E4 — exact descriptor and controller compatibility limits

Extend existing **appBarMenuVersion to 3**, including v2 flat AppBar behavior plus
body anchors and hierarchical declarations. Existing symbol and measurement
context field are reused; no renamed/new capability endpoint. Flat AppBar anchors
may still emit v2 for a known v2 host; body or nested requests require 3 and must
never be downgraded/flattened. Hosts advertising 3 accept strict v2 and v3.

v3 JSON root keys remain exactly version, owner, enabled,
iosPreferredElementSize and items. version=3; owner remains positive signed-64
range encoded as 16 lowercase hexadecimal digits. iosPreferredElementSize stays
null for this Dart facade. Each row retains exactly token, label, enabled,
checked, icon, iconColor and adds **children**. children=null denotes an existing
leaf; children=[] denotes a disabled empty submenu; children=[...] denotes an
enabled nonempty submenu. Submenu checked must be null. Existing leaf check/icon
validation remains. Token uniqueness covers the entire tree. Unknown fields,
inconsistent enabled/children, invalid nesting/content and structural selection
tokens fail pre-effect validation. Existing record/batch transport size bounds
still apply; do not silently truncate hierarchy.

Keep **ABI8**, opcode 0x10 and its 17-byte id/owner/active payload, selection's
8-byte token and lifecycle's 9-byte owner/bool. No new mutation, event kind, native
view type, FFI entry point, renderer or transport. Same bytes on FFI/dev paths.
NATM23 above is the only new binary record version proposed.

`MenuController.close()` closes the entire application menu. Existing attached
flat `closeChildren()` no-op stays intact. For an anchor containing SubmenuButton,
**closeChildren is not admitted and raises a clear UnsupportedError**. Do not
leave the flat no-op silently active for hierarchy or dismiss the whole root as
if that were Flutter closeChildren. Pinned Flutter closes descendants while
leaving root open; public UIKit exposes full-menu dismissal but no established
child-only programmatic dismissal. Submenu controller/onOpen/onClose and child
isOpen observation are likewise not admitted. Root native observation is unchanged.

## Runtime boundary and acceptance

Android keeps minSdk24/target36/compile37 and existing Compose build/dependencies.
Modern UIKit uses the current >=17.4 mapping; fresh body/hierarchy execution is
still required. Existing automatic overflow remains AppCompat on Android and the
accepted callback-controlled UIKit bar edit-menu path; it is visually different
from a visible Expressive popup. E3 does not migrate automatic overflow.

Preserve the **documented, unresolved** iOS16–17.3 edit-menu wrapper contract;
do not silently add/remove an activation or claim it satisfies direct opening.
Extend its descriptor/native hierarchy only if approved; no cross-floor admission
until actual application input on an existing authorized 16–17.3 target and the
known direct-opening conflict are resolved. No such runtime is installed here.
iOS18 XS and 26/27 do not verify it. UIKit<16 capability behavior remains unchanged.
No essential-action no-op or raised deployment floor is proposed.

The owner approved **E1, E2, E3 and E4 as bounded above**. It permits
implementation and focused verification, not declaring full acceptance. The exact
owners, regression matrix and pending environment prerequisite are in README.md.
Phase15 remains open.

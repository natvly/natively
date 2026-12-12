# ADR-0058 — Retained accessory above the legacy iOS tab bar

Status: scoped placement and v12 compatibility contract approved in
coordinating review. The Verification section records the physical iOS 18
results. The release candidate's fresh physical run remains open.

## Scope

Use the existing `NavigationBar.ios.bottomAccessory` builder for one
regular accessory above the actual legacy bottom `UITabBar` from iOS 15
through iOS 18. The generated iOS host has deployment target 15.0. The
standalone Swift package has target 16.0. The legacy placement uses UIKit
APIs available at the generated host's floor, which is also the lower bound
for this capability. The generated runner includes the iOS 15 mapping.
The owner's 25 November recording shows the reference behavior. The strip
stays above the selector while the list scrolls. The strip's contents and
actions are app-authored. This preserves the public builder and content
restrictions in [ADR-0045](0045-native-subtree-hosting-for-appbar-composition.md#paired-uikit-bottom-accessory)
and the standalone and paired route ownership in
[ADR-0053](0053-scaffold-navigation-shell.md).

A small, fixed, 52-point native allocation spans the stock bottom strip's
width and ends at its top edge. The height belongs to the framework's
compatibility presentation. App content uses the actual reported width and
height. UIKit retains the stock selector, native items, safe-area
geometry and interaction. The accessory uses its own clipped container
and UIKit descendants for hit testing and accessibility. A hidden or
non-bottom selector does not expose the strip. In particular, a paired
top bar or sidebar on iPad does not become a second placement. The
compatible Dart and native accessory identity survives tab selection,
route coverage and reattachment. Explicit removal releases the slot.

## Ownership and placement

- Reuse the existing `NativePresentationRoot`, `_TabAccessoryContent`,
  allocation event and native accessory content wrapper. Neither an
  independent app route nor a second tab controller is needed.
- For standalone, a dedicated footer container wraps the existing stock
  `NativelyNavigationBarView`. It is a normal native UIView with the bar
  as its single logical native child. The retained accessory is hosted
  alongside the bar within that container. The existing allocation
  handshake gives Scaffold the extra regular height above its existing
  base bar and safe-area reservation. The bar remains in its usual
  lower bounds. The footer participates in ordinary Scaffold layout and
  releases the accessory when its current association is cleared. The
  zero-height reservation keeps the same bar when the builder is absent.
- For paired, host the same accessory root alongside the native bottom
  bar in the existing `UITabBarController` view. Its live bounds
  determine the allocation. Extend the existing legacy branch viewport
  calculation up to the accessory's top edge when the strip is visible.
  The branch Navigator and selected pane still own their original
  content. Both paths keep the final scroll row above the reserved
  footer through their existing layout behavior.
- Reuse the existing publication and native retirement rules. Report
  layout only for the current attached presentation. No app callbacks
  are invoked while creating or sizing the native wrapper.
- iOS 26 and later keep `UITabAccessory` and its regular/inline
  placement, native hit routing, minimization and detached Search.
  Earlier hosts without the new capability and Android keep their
  ordinary selector and the app's functional in-route controls.

## Compatibility and wire

Advertise navigation bar options capability 12. On iOS versions before
26, require metadata version 12 on standalone and paired declarations
with the existing positive `iosBottomAccessoryRoot` field. Other
declarations keep their existing metadata version. On iOS 26 and later,
the existing modern metadata versions remain in use, including when
capability 12 is available. No new mutation, event or measurement packet.
Intrinsic tab measurements still omit the accessory association.

The legacy accessory always reports placement 1. Paired reuses its
current viewport payload verbatim. The legacy standalone version-12
payload uses the existing standalone format. Its clearance field is
the incremental accessory height above the measured base tab chrome,
whereas the modern form reports its existing combined resting clearance.
Dart selects the interpretation from the negotiated runtime and metadata.
Both use the existing root ID check, attachment acknowledgement and
retirement. A host below 12 receives the previous ordinary payload on
earlier iOS. A current host on iOS 26+ keeps the existing v8/v10/v11
contracts and rejects the legacy form.

## Required evidence

Use the authorized iPhone XS to exercise standalone and paired regular
placement, normal body scrolling and final-row clearance, a stateful
non-player accessory with counted taps, tab selection, route push/Back
and explicit removal. Record the device OS and build. Verify modern
regular/inline placement, Search, hits and retention on existing
simulators, and exercise earlier-host and platform fallback without
requiring a second app declaration.

## Verification

On a physical iPhone XS running iOS 18.7.12 (22H390), both public
compositions passed in Profile with a stateful counter. Insets, taps and
the larger text layout were measured with the system accessibility tree.
The stock bar occupied y=729–812, the accessory occupied y=677–729, and
the last tappable row occupied y=625–677 in both cases. Clearing restored
the viewport to y=729 with the same stock bar frame. Re-adding mounted a
fresh counter. Scrolling, ordinary destination changes and detail/Back
preserved the visible accessory and its compatible state.

Bootstrap tests cover the negotiated iOS 15 floor, older hosts, Android,
omission, retirement and stale allocation owners. The generated arm64
Profile runner, Dart app framework and Flutter engine all declare iOS 15
as their minimum. Native execution on iOS 15–17, legacy iPad top and
sidebar presentations, system accessibility text sizes and spoken output
remain open.

Matched Debug runs on the same iPhone 17e simulators with iOS 26.4 and
iOS 27.0 compared the frozen framework with ADR-0058 enabled and with
only its runtime changes removed. Both compositions restored regular
placement after Search Close, then minimized and accepted the inline tap.
UIKit registered all 88 test drags across the eight sequences. Both
variants reproduced a prepared-range hold in Natively's lazy scroll host.
Reverse scrolling settled at the lower prepared bound with the accessory
inline. Forward dragging reached the upper prepared bound with the last
row still outside the tappable viewport.

The follow-up trace found a projection failure during reverse reuse. A
descendant of an exiting row opened a no-slot publication when the row
was rebound as a spacer. The publication rejected the ordinary retained
row order, leaving native scrolling with an expired prepared range.
[ADR-0052](0052-lazy-row-reuse-for-stateless-rows.md) clarifies that this
removal belongs to the normal lazy range update. After that correction,
both bar modes on iOS 26.4 and 27.0 restored regular placement on reverse
and reached the final row. Search, the inline action and detail Back
preserved the counter. UIKit continued to own scrolling and minimization.

## iOS 18 bottom-strip underlap

The 25 November 22:42 recording shows an inset card pinned above the
bottom tab bar while rows remain visible in the card's exposed margins.
This works in both appearances. The current 52-point material strip
clips the card's shadow at its boundaries and ends the content viewport
at the top of the strip.

In a disposable public UIKit control running on the iOS 26.4 simulator,
a 64-point transparent, unclipped carrier sat directly above the real
`UITabBar`. A `UITableView` extended to the bar's top with a 64-point
bottom content and indicator inset. Its final row ended at the
carrier's top. An exposed-margin hit went to the table and a button hit
went to the accessory. XCTest scrolled from the margin in light and
dark appearance, counted one button activation, tapped the fully
visible final row and selected the other stock tab. The button frame
and its counter remained stable. The physical iPhone XS with iOS
18.7.12 (22H390) passed the same touch sequence in forced light and dark.
The tab bar was y729–812, the accessory y665–729, and the table extended
to y729. Its final row rested at y613–665. Native hit testing reached
the table through the margin and the Play button over the card.

The approved amendment applies to a visible bottom placement on iOS
18.x with navigation-bar options capability and metadata version 13.
It uses the existing builder, root association and retirement paths.
Version 12 keeps the existing 52-point reserved layout on iOS 15–17
and on older iOS 18 hosts. Modern UIKit accessory paths keep their
existing version and ownership. An iPad sidebar or top tab bar has no
legacy bottom placement.

- UIKit retains the stock tab bar and owns its interaction. The
  framework allocates 64 points for the retained accessory. App
  content owns its surface, shape, typography, effects and controls.
  The transparent carrier lets an app shadow paint beyond its bounds
  but accepts hits only on the mounted accessory content. A transparent
  host or presentation root in an exposed margin passes the hit on.
- Keep drawable bounds and resting clearance distinct at a route's
  eligible vertical primary scroll. Its content may draw behind the
  accessory, and its last row must rest above the allocation. Reserve
  the accessory normally for other bodies. One clearance owner must
  account for the live bottom obstruction, with no duplicate inset
  when the keyboard, system safe area or an authored padding is present.
- The direct standalone Scaffold owns its measured footer and the
  overlap of one primary scroll. Paired placement retains the existing
  branch Navigator and selected pane. The selected pane reports the
  drawable viewport and its resting clearance. The existing page
  outlet and measured body layout carry that clearance through
  selection, coverage and removal.

Coordinating review approved version 13 for standalone and paired bottom
placement on iOS 18.x. Direct standalone Scaffold extends the eligible
scroll viewport by the measured accessory height, up to the stock bar's
top, and contributes
that height once to the existing primary-scroll padding. The retained
footer carrier keeps the stock bar's bounds and passes exposed hits to
the body. The existing accessory allocation packet reports the
incremental height. An unchanged version-12 declaration still decodes
and retains its earlier behavior even on a version-13 host.

The paired stock containment control on the same physical XS used the
existing containment shape of one selected pane and one branch
`UINavigationController`. A primary table reached its clear final row.
Switching that branch's content to a static control, covering it with a
detail page, and moving between tabs retained the clearance and fixed
Play frame. Returning to the primary content restored its endpoint.

Paired version 13 ends the selected pane's drawable viewport at the
stock bottom bar's top. Its existing viewport event carries the selected
index, current accessory root, incremental bottom clearance and
ordinary environment. A zero clearance means the current association
is not in a visible bottom position. The old event and root frame
contract still apply when the version-13 association is omitted.
The event is sampled from current native attachment state before
publication. Dart validates the packet and current root and selected
index before consuming it or applying the existing attachment/readiness
handshake.

The pane carries clearance to its existing route measurement boundaries.
A branch Navigator keeps its identity and sends the independent
clearance to native page presentations only. A branch body without its
own Navigator consumes it at the pane boundary. The common Scaffold
body layout reserves static content and gives one eligible vertical
primary scroll the drawable area and matching resting clearance.
The app subtree stays mounted across clearance changes. The accessory
contributes no system-safe-area or keyboard inset.

Verify both bar modes, generic retained
interactive content, exact hit boundaries, final-row reachability,
light and dark, tab/route changes, retirement, and the ordinary
version-12 and iOS 26+ paths. Actual Chat must show a row passing
behind the pinned card and keep its last row fully visible and
tappable in the same run. Use counted actions in a disposable copy to
verify native button dispatch where the app callbacks are empty.

On the physical XS, the Chat Release fixture kept the accessory fixed
through a drag starting at x8, y696.5 in light and dark appearance.
Its list extended to the stock bar at y729. In dark appearance, the
final one of 100 remotely loaded contacts was fully
visible above the accessory and accepted a test tap. The authored
contact row has no navigation action. An otherwise layout-identical
diagnostic copy recorded one Play and one Forward callback.

The same physical device also exercised a general stateful counter
and a 34-row fixture in both bar modes. Selection changes preserved
the counter. The last row reached y613–665 at rest, activated detail,
and survived Back to the list. The first standalone implementation
returned from the static tab one accessory height short of the endpoint.
The same app, data, iOS version, and gestures returned at y677 with
version 12, and at y729 with the first version-13 implementation.

The lazy scroll now leaves offset settlement to the native geometry
owner while measured accessory padding transfers on a tab change. The
idle UIKit frame setter uses the existing host mapping guard while the
batch applies the remaining content extent and inset changes. This
keeps transient UIKit clamps from replacing the settled position.
On the matched XS rerun, version 13 restored the final row to
y613–665 immediately on return and opened its detail on the first tap.
Version 12 restored the former y677 endpoint. The existing active
touch, deceleration and animation ownership still applies.

The final build passed the Search query and Close, regular and inline
actions, reverse scroll, final-row tap, and Back sequence in both modes
on the iOS 26.4 iPhone 17 simulator. On the iOS 27.0 iPhone 17 simulator,
the first driver attempt at Close used the keyboard-hidden position
y822 while the visible button was centered at y514. An instrumented
stock UIKit control and both Natively modes reproduced the same outcome:
the tap hid the keyboard and left the editor active. Tapping the current
Close control then delivered the action to UIKit and completed dismissal.

With the live Close target, both Natively modes restored the feed,
accepted one tap in regular placement and one inline, opened the final
row, and retained the counter after Back. A matched reverse drag moved
the list by about 279 points. The accessory remained inline after that
drag and after a subsequent drag to the top in stock UIKit and both
Natively modes on this simulator.

## Retained clearance during standalone scroll-to-scroll selection

Coordinating review approved this bounded correction subject to the matched
iOS 18 device test. It applies to the direct standalone version-13
underlap. An inactive outer scroll in a retained IndexedStack can keep
the resting clearance it already had while the active branch still
extends the same Scaffold body with the same measured clearance. An
inactive scroll never acquires new clearance and cannot take over active
scroll nomination, input or accessibility.

The 18.7.12 Profile trace for a Scaffold with two scrolling branches and
no AppBar held the viewport at 729 points. Removing the inactive Feed
scroll's 64-point padding reduced content height from 1,930 to 1,866
points. UIKit correctly settled 1,201 at 1,137. Returning to Feed restored
the content height while the offset stayed at 1,137, moving the final row
from y613–665 to y677–729. The prior native batch guard covers transient
geometry during an update. Here both intermediate and final geometry
committed.

Scaffold still owns the measured overlap and its invalidation. The
existing primary-scroll scope keeps the compatible padding on the retained
inactive child. No extra offset or native request is recorded. Leaving
the underlap through a static branch, obstruction by the keyboard or
accessory removal revokes the held padding. The ordinary layout and
UIKit's settled offset own those changes. A changed clearance is also
resolved by the ordinary layout. The paired, modern, and older-host
paths retain their existing policies.
